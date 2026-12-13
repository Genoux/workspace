import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory, mkdtemp
import tomllib
from urllib.parse import urlsplit


def safe_url(value):
    parsed = urlsplit(value)
    if (parsed.scheme != "https" or not parsed.hostname or parsed.username is not None
            or parsed.query or parsed.fragment or not parsed.path.strip("/")
            or any(c.isspace() or not c.isprintable() for c in value)):
        raise ValueError("Use an HTTPS repository URL without embedded credentials.")
    return value


def github():
    if subprocess.run(["gh", "auth", "status"], capture_output=True).returncode:
        if input("Open GitHub CLI sign-in? [y/N] ").lower() != "y":
            return None
        subprocess.run(["gh", "auth", "login", "--hostname", "github.com"], check=True)
    output = subprocess.check_output(
        ["gh", "repo", "list", "--limit", "100", "--json", "nameWithOwner,url"], text=True)
    repos = json.loads(output)
    repos.sort(key=lambda r: not re.search("chezmoi|dotfiles", r["nameWithOwner"], re.I))
    for index, repo in enumerate(repos, 1):
        print(index, repo["nameWithOwner"])
    choice = input("Repository number (blank cancels) ").strip()
    if not choice.isdecimal() or not 1 <= int(choice) <= len(repos):
        return None
    return safe_url(repos[int(choice) - 1]["url"])


def review_tree(files):
    markers = [name for name in files if name.startswith((".chezmoi", "dot_", "private_", "symlink_", "run_"))]
    scripts = [name for name in files if name.startswith(("run_", "modify_")) or name.endswith(".tmpl")]
    print(f"{len(files)} files, {len(markers)} Chezmoi candidates, {len(scripts)} scripts or templates.")
    for name in files[:40]:
        print(" ", ascii(name))
    if len(files) > 40:
        print(f"Plus {len(files) - 40} more files.")
    if not markers:
        print("No common Chezmoi markers. Check the repository structure before proceeding.")
    print("Only trust sources you have reviewed. Even a template can run commands on your machine.")
    return input("Type TRUST to connect without applying files, or press Enter to cancel. ") == "TRUST"


def connect(method, target, staging=False):
    if not target.is_absolute() or os.path.lexists(target):
        raise ValueError("Refusing to replace an existing source.")
    if method == "local":
        raw = input("Existing Chezmoi source folder (blank cancels) ").strip()
        if not raw:
            return
        folder = Path(raw).expanduser().resolve(strict=True)
        if not folder.is_dir() or folder == Path.home() or target.is_relative_to(folder):
            raise ValueError("Choose a dedicated source directory.")
        if review_tree(sorted(p.name for p in folder.iterdir() if p.name != ".git")):
            target.parent.mkdir(parents=True, exist_ok=True)
            target.symlink_to(folder, target_is_directory=True)
            if not staging:
                print("Connected. No files applied. Reopen Chezmoi to review changes for this device.")
        return
    url = github() if method == "github" else safe_url(input("HTTPS repository URL ").strip())
    if not url:
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=target.parent) as tmp:
        repo = Path(tmp) / "source"
        git = ["git", "-c", "protocol.allow=never",
               "-c", "protocol.https.allow=always"]
        if method == "github":
            git.extend(["-c", "credential.https://github.com.helper=!gh auth git-credential"])
        subprocess.run([*git, "clone", "--no-checkout", "--no-recurse-submodules", "--", url, repo], check=True)
        files = subprocess.check_output([*git, "-C", repo, "ls-tree", "-rz", "--name-only", "HEAD"])
        if not review_tree(os.fsdecode(files).rstrip("\0").split("\0")):
            return
        subprocess.run([*git, "-C", repo, "checkout", "--quiet", "HEAD"], check=True)
        if os.path.lexists(target):
            raise ValueError("The source appeared during setup.")
        repo.rename(target)
    if not staging:
        print("Connected. No files applied. Review any configuration template before initialization. Reopen Chezmoi to review changes.")


def config_with_source(original, folder):
    before = tomllib.loads(original)
    entry = "sourceDir = " + json.dumps(str(folder), ensure_ascii=False)
    if "sourceDir" in before:
        result = re.sub(r"(?m)^[ \t]*sourceDir[ \t]*=.*$", lambda _: entry, original, count=1)
    else:
        result = entry + "\n" + original
    if tomllib.loads(result) != {**before, "sourceDir": str(folder)}:
        raise ValueError("This configuration needs a manual source change. Use Edit configuration.")
    return result


def switch_source(method, current, config):
    if not current.is_absolute() or not current.is_dir():
        raise ValueError("Reopen Chezmoi to connect a source.")
    if not config.is_absolute() or config.suffix != ".toml" or config.is_symlink():
        raise ValueError("Use Edit configuration to change the source in this custom configuration.")
    before = config.read_bytes() if config.exists() else None
    original = (before or b"").decode()
    print("Current folder:", ascii(str(current)))
    print("The old folder stays in place. The new source will have access to your Chezmoi configuration.")
    data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "chezmoi-sources"
    data.mkdir(mode=0o700, parents=True, exist_ok=True)
    with TemporaryDirectory(dir=data) as tmp:
        candidate = Path(tmp) / "source"
        connect(method, candidate, staging=True)
        if not candidate.is_dir():
            return
        if candidate.resolve() == current.resolve():
            raise ValueError("This folder is already connected.")
        if input("Type SWITCH to use this source without applying files. Enter cancels. ") != "SWITCH":
            return
        folder = candidate.resolve()
        if not candidate.is_symlink():
            folder = Path(mkdtemp(prefix="saved-", dir=data)) / "source"
            candidate.rename(folder)
        updated = config_with_source(original, folder)
        config.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        with TemporaryDirectory(dir=config.parent) as staging:
            replacement = Path(staging) / "config"
            replacement.write_text(updated)
            replacement.chmod(0o600)
            if config.is_symlink() or (config.read_bytes() if config.exists() else None) != before:
                raise ValueError("Your configuration changed during setup. Reopen Chezmoi.")
            if before is not None:
                backup = Path(mkdtemp(prefix="before-switch-", dir=config.parent)) / config.name
                backup.write_bytes(before)
                backup.chmod(0o600)
                print("Previous configuration:", ascii(str(backup)))
            replacement.replace(config)
    print("Source changed. Reopen Chezmoi to review differences. No home files were applied.")


def incoming(source):
    from chezmoi_summary import comparison_target, relationship

    git = ["git", "--no-optional-locks", "-C", source]

    def read(*args):
        return subprocess.check_output([*git, *args], text=True, timeout=15).strip()

    target = comparison_target(source)
    if not target or Path(read("rev-parse", "--show-toplevel")).resolve() != source.resolve():
        raise ValueError("Review this repository manually. No source files were changed.")
    remote, ref = target
    branch = read("symbolic-ref", "--short", "HEAD")
    head = read("rev-parse", "HEAD")
    print("Comparing", ascii(branch), "with", ascii(remote), ascii(ref))
    if input("Fetch the online history for review? [y/N] ").lower() != "y":
        return
    subprocess.run([*git, "fetch", "--no-tags", "--no-recurse-submodules", "--", remote, ref], check=True)
    revision = read("rev-parse", "--verify", "FETCH_HEAD^{commit}")
    result = relationship(git, head, revision)
    if result != "behind":
        print({"same": "No incoming changes.", "ahead": "Your local history is ahead. Nothing was uploaded.",
               "diverged": "Both copies changed. Reconcile them manually."}.get(result, "Review the history manually."))
        print("Preview only. Your working tree and home files are unchanged.")
        return
    subprocess.run([*git, "--no-pager", "log", "--oneline", "--max-count=20", f"{head}..{revision}"], check=True)
    subprocess.run([*git, "--no-pager", "diff", "--no-ext-diff", "--stat", head, revision], check=True)
    if read("status", "--porcelain"):
        print("Preview only. Save your local edits separately before updating.")
        return
    print("Only update from a trusted source. Chezmoi templates can run commands when you check settings.")
    if input("Type UPDATE to fast-forward the saved copy only. Enter cancels. ") != "UPDATE":
        return
    if (read("rev-parse", "HEAD") != head or read("symbolic-ref", "--short", "HEAD") != branch
            or read("status", "--porcelain") or comparison_target(source) != target):
        raise ValueError("Your source changed during review. Check again.")
    subprocess.run([*git, "-c", "core.hooksPath=/dev/null", "merge", "--ff-only", "--no-overwrite-ignore",
                    "--no-edit", revision], check=True)
    print("Saved copy updated. Reopen Chezmoi and review changes before applying them to this device.")
