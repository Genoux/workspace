import os
from pathlib import PurePosixPath
import re
import subprocess


GROUPS = {
    ".claude": "Claude", ".codex": "Codex", ".gemini": "Gemini",
    ".gitconfig": "Git", ".gitignore": "Git", ".ssh": "SSH", ".gnupg": "GnuPG",
    ".vim": "Vim", ".vimrc": "Vim", ".tmux.conf": "tmux", ".tmux": "tmux",
    ".bashrc": "Bash", ".bash_profile": "Bash", ".zshrc": "Zsh", ".zprofile": "Zsh",
    ".zshenv": "Zsh", ".profile": "Login shell", "AGENTS.md": "Agent instructions",
    "CLAUDE.md": "Claude", "GEMINI.md": "Gemini",
}
APPS = {
    "nvim": "Neovim", "hypr": "Hyprland", "git": "Git", "quickshell": "QuickShell",
    "ghostty": "Ghostty", "Code": "VS Code", "fish": "Fish", "tmux": "tmux",
    "gh": "GitHub CLI", "chezmoi": "Chezmoi", "kitty": "Kitty",
}


def application(path):
    parts = PurePosixPath(path).parts
    if not parts:
        return "Other settings"
    if parts[0] == ".config" and len(parts) >= 3:
        app = parts[1]
        if re.fullmatch(r"[\w-]{1,32}", app):
            return APPS.get(app, app.replace("-", " ").replace("_", " ").capitalize())
    return GROUPS.get(parts[0], "Other settings")


def summarize(managed, changes):
    groups = {}
    for name in managed:
        label = application(name)
        groups.setdefault(label, {"name": label, "files": 0, "changed": 0})["files"] += 1
    for change in changes:
        label = application(change["path"])
        groups.setdefault(label, {"name": label, "files": 0, "changed": 0})["changed"] += 1
    return sorted(groups.values(), key=lambda g: (-g["changed"], -g["files"], g["name"]))


def comparison_target(source):
    git = ["git", "--no-optional-locks", "-C", source]
    try:
        tracking = subprocess.check_output([
            *git, "for-each-ref", "--format=%(HEAD) %(upstream:remotename) %(upstream:remoteref)",
            "refs/heads/",
        ], text=True, stderr=subprocess.DEVNULL)
        for row in tracking.splitlines():
            if row.startswith("* "):
                fields = row.split()
                if len(fields) == 3 and fields[1] != ".":
                    return fields[1], fields[2]
        remotes = subprocess.check_output([*git, "remote"], text=True, stderr=subprocess.DEVNULL).splitlines()
        if len(remotes) == 1:
            return remotes[0], "HEAD"
    except (OSError, subprocess.CalledProcessError):
        pass
    return None


def source_label(source, target):
    if target:
        try:
            url = subprocess.check_output(
                ["git", "--no-optional-locks", "-C", source, "remote", "get-url", "--", target[0]],
                text=True, stderr=subprocess.DEVNULL, timeout=5).strip()
            name = re.fullmatch(r"(?:https://github\.com/|git@github\.com:)([\w.-]+/[\w.-]+)", url)
            if name:
                return name[1].removesuffix(".git")
        except (OSError, subprocess.SubprocessError):
            pass
    label = source.resolve().name
    return label if label.isprintable() else "Chezmoi"


def relationship(git, head, revision, env=None):
    if head == revision:
        return "same"
    for first, second, result in ((head, revision, "behind"), (revision, head, "ahead")):
        check = subprocess.run([*git, "merge-base", "--is-ancestor", first, second],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5, env=env)
        if check.returncode == 0:
            return result
        if check.returncode != 1:
            # ls-remote returns a hash without downloading the corresponding commit.
            return "different"
    return "diverged"


def compare_online(source, target, dirty):
    remote, ref = target
    git = ["git", "--no-optional-locks", "-C", source]
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_ASKPASS="false",
               GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=yes",
               GIT_ALLOW_PROTOCOL="https:ssh", GIT_NO_LAZY_FETCH="1")
    try:
        answer = subprocess.check_output(
            [*git, "ls-remote", "--exit-code", "--", remote, ref], env=env,
            stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True, timeout=15)
        revision = next(row.split("\t")[0] for row in answer.splitlines() if row.endswith("\t" + ref))
        head = subprocess.check_output([*git, "rev-parse", "HEAD"], text=True, stderr=subprocess.DEVNULL).strip()
        result = relationship(git, head, revision, env)
        return "localEdits" if dirty and result == "same" else result
    except (OSError, subprocess.SubprocessError, StopIteration):
        return "offline"
