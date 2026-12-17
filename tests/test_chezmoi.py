import json
import os
from pathlib import Path
import shutil
import subprocess

import pytest

HELPER = Path(__file__).resolve().parents[1] / "bin/dotfiles-chezmoi"


@pytest.fixture
def home(tmp_path):
    if not shutil.which("chezmoi"):
        pytest.skip("optional chezmoi binary missing")
    return tmp_path


def run(home, action="status", answer="", path=None):
    env = {"HOME": str(home), "PATH": path or os.environ["PATH"]}
    return subprocess.run([HELPER, action], input=answer, env=env, capture_output=True, text=True, timeout=10)


def status(home, **kwargs):
    return json.loads(run(home, **kwargs).stdout)


def source(home):
    directory = home / "custom source"
    directory.mkdir()
    config = home / ".config/chezmoi/chezmoi.toml"
    config.parent.mkdir(parents=True)
    config.write_text(f'sourceDir = "{directory}"\n')
    return directory


def test_missing_binary(tmp_path):
    (tmp_path / "python3").symlink_to(shutil.which("python3"))
    assert status(tmp_path, path=str(tmp_path)) == {"state": "missing"}


def test_no_source(home):
    assert status(home) == {"state": "unconfigured"}


def test_review_keeps_content_out_of_status_and_requires_confirmation(home):
    repo = source(home)
    (repo / "dot_example file").write_text("only visible on review\n")
    result = status(home)
    assert result["source"] == str(repo)
    assert result["repo"] is None
    assert result["managed"] == 1
    assert result["changes"][0]["path"] == ".example file"
    assert "only visible" not in str(result)
    assert "only visible" in run(home, "review", "n\n").stdout
    assert not (home / ".example file").exists()
    assert run(home, "verify").returncode != 0


def test_workspace_path_blocks_apply(home):
    repo = source(home)
    (repo / "dot_config").mkdir()
    (repo / "dot_config/quickshell").write_text("conflict\n")
    assert any(c["protected"] for c in status(home)["changes"])
    assert run(home, "review", "y\n").returncode != 0
    assert not (home / ".config/quickshell").exists()


def test_separate_build_protects_the_installed_workspace_by_real_path(home):
    repo = source(home)
    workspace = home / "Projects/workspace"
    workspace.mkdir(parents=True)
    link = home / ".local/share/dotfiles"
    link.parent.mkdir(parents=True, exist_ok=True)
    link.symlink_to(workspace)
    managed = repo / "Projects/workspace"
    managed.mkdir(parents=True)
    (managed / "settings").write_text("replacement\n")
    assert status(home)["changes"][0]["protected"]
    assert run(home, "review", "y\n").returncode != 0
    assert not (workspace / "settings").exists()


def test_does_not_run_scripts(home):
    repo = source(home)
    (repo / "run_setup.sh").write_text("#!/bin/sh\ntouch ~/ran\n")
    assert any(c["action"] == "R" for c in status(home)["changes"])
    assert "touch ~/ran" in run(home, "diff").stdout
    assert run(home, "review", "y\n").returncode != 0
    assert not (home / "ran").exists()


def test_status_does_not_confuse_source_edits_with_home_drift(home):
    repo = source(home)
    subprocess.run(["git", "init", "-q", repo], check=True)
    (repo / "dot_test").write_text("same\n")
    (home / ".test").write_text("same\n")
    result = status(home)
    assert result["repo"]["changes"] == 1
    assert result["changes"] == []


def test_local_setup_requires_trust_and_never_applies(home):
    repo = home / "candidate"
    repo.mkdir()
    (repo / "dot_example").write_text("personal\n")
    (repo / "run_start.sh").write_text("#!/bin/sh\ntouch ~/started\n")
    assert run(home, "local", f"{repo}\n\n").returncode == 0
    assert status(home)["state"] == "unconfigured"
    assert run(home, "local", f"{repo}\nTRUST\n").returncode == 0
    assert not (home / ".example").exists()
    assert not (home / "started").exists()
    assert status(home)["state"] == "ready"


def test_reject_existing_source_and_embedded_credentials(home):
    assert run(home, "url", "https://user:password@example.invalid/repo\n").returncode != 0
    repo = source(home)
    assert run(home, "local", "/tmp\nTRUST\n").returncode != 0
    assert repo.is_dir()


def test_apply_one_file_after_review(home):
    if not shutil.which("script"):
        pytest.skip("needs a test terminal")
    repo = source(home)
    (repo / "dot_example file").write_text("reviewed\n")
    result = subprocess.run(["script", "-qec", f"{HELPER} review", "/dev/null"],
                            env={"HOME": str(home), "TERM": "dumb", "PATH": os.environ["PATH"]},
                            input="y\ny\n", text=True, capture_output=True, timeout=8)
    assert result.returncode == 0, result.stdout
    assert (home / ".example file").read_text() == "reviewed\n"
    assert run(home, "verify").returncode == 0


def test_custom_destination_does_not_apply_to_home(home):
    source(home)
    config = home / ".config/chezmoi/chezmoi.toml"
    config.write_text(config.read_text() + f'destDir = "{home}/other"\n')
    (home / "other").mkdir()
    assert run(home, "review", "y\n").returncode != 0


def test_fetch_preview_preserves_local_edits(home):
    repo = source(home)
    env = {"HOME": str(home), "PATH": os.environ["PATH"], "GIT_CONFIG_GLOBAL": "/dev/null"}
    subprocess.run(["git", "clone", "--quiet", "--shared", "--no-checkout", "--single-branch",
                    HELPER.parents[1], repo], env=env, check=True)
    (repo / "local").write_text("keep me")
    git = ["git", "-C", repo]
    before = subprocess.check_output([*git, "status", "--porcelain"], env=env)
    result = run(home, "incoming", "y\n")
    assert result.returncode == 0, result.stderr
    assert "Preview only" in result.stdout
    assert (repo / "local").read_text() == "keep me"
    assert subprocess.check_output([*git, "status", "--porcelain"], env=env) == before


def test_github_selection_requires_trust_before_checkout(home):
    fake = home / "bin"
    fake.mkdir()
    gh = fake / "gh"
    gh.write_text("""#!/bin/sh
if [ "$1" = repo ]; then
  echo '[{"nameWithOwner":"example/chezmoi","url":"https://github.com/example/chezmoi"}]'
fi
""")
    git = fake / "git"
    git.write_text("""#!/bin/sh
case " $* " in
  *" clone --no-checkout "*) echo clone >> "$HOME/log";;
  *" ls-tree "*) printf 'dot_zshrc\\0run_setup.sh\\0';;
  *) echo unexpected >> "$HOME/log"; exit 1;;
esac
""")
    for path in [gh, git]:
        path.chmod(0o700)
    result = run(home, "github", "1\nno\n", path=f"{fake}:{os.environ['PATH']}")
    assert result.returncode == 0, result.stderr
    assert "run_setup.sh" in result.stdout
    assert (home / "log").read_text() == "clone\n"
    assert status(home)["state"] == "unconfigured"


def test_new_nested_file_counts_once_without_flagging_parent_directories(home):
    repo = source(home)
    config = repo / "dot_config/editor"
    config.mkdir(parents=True)
    (config / "settings").write_text("new\n")
    assert status(home)["changes"] == [
        {"path": ".config/editor/settings", "local": " ", "action": "A", "protected": False}
    ]
    assert not (home / ".config/editor/settings").exists()


def test_removal_stays_visible_and_blocks_apply(home):
    repo = source(home)
    (repo / ".chezmoiremove").write_text(".old\n")
    (home / ".old").write_text("keep\n")
    assert status(home)["changes"][0]["action"] == "D"
    assert ".old" in run(home, "diff").stdout
    assert "Would delete" in json.loads(run(home, "file-diff").stdout)["lines"]
    assert run(home, "verify").returncode != 0
    assert run(home, "review", "y\n").returncode != 0
    assert (home / ".old").read_text() == "keep\n"


def test_connected_folder_distinguishes_new_changed_and_matching_files(home):
    folder = home / "my dotfiles"
    folder.mkdir()
    (folder / "dot_new").write_text("new\n")
    (folder / "dot_different").write_text("updated\n")
    (home / ".different").write_text("original\n")
    assert run(home, "local", f"{folder}\nTRUST\n").returncode == 0
    snapshot = status(home)
    assert snapshot["state"] == "ready"
    assert snapshot["name"] == folder.name
    assert {c["path"]: c["action"] for c in snapshot["changes"]} == {".new": "A", ".different": "M"}
    assert not (home / ".new").exists()
    assert (home / ".different").read_text() == "original\n"
    (home / ".new").write_text("new\n")
    (home / ".different").write_text("updated\n")
    assert status(home)["changes"] == []


def test_nested_review_includes_only_missing_parent_folders(home):
    if not shutil.which("script"):
        pytest.skip("needs a test terminal")
    repo = source(home)
    folder = repo / "dot_config/editor"
    folder.mkdir(parents=True)
    (folder / "settings").write_text("nested\n")
    (repo / "dot_config/empty").mkdir()
    before = (home / ".config").stat().st_mode
    result = subprocess.run(["script", "-qec", f"{HELPER} review", "/dev/null"],
                            env={"HOME": str(home), "TERM": "dumb", "PATH": os.environ["PATH"]},
                            input="y\na\n", text=True, capture_output=True, timeout=8)
    assert result.returncode == 0, result.stdout
    assert (home / ".config/editor/settings").read_text() == "nested\n"
    assert not (home / ".config/empty").exists()
    assert (home / ".config").stat().st_mode == before
    assert status(home)["changes"] == []


@pytest.mark.parametrize("mask", [0o022, 0o027])
def test_preview_compares_with_the_desktop_mask_and_blocks_writes(home, mask):
    repo = source(home)
    (repo / "dot_configfile").write_text("unchanged\n")
    target = home / ".configfile"
    target.write_text("unchanged\n")
    target.chmod(0o666 & ~mask)
    env = {"HOME": str(home), "PATH": os.environ["PATH"], "QS_CHEZMOI_PREVIEW_HELPER": str(HELPER)}
    if mask != 0o022:
        env["QS_CHEZMOI_PREVIEW_UMASK"] = format(mask, "04o")

    def preview(action):
        return subprocess.run([HELPER, action], env=env, umask=0o077, capture_output=True,
                              text=True, input="", timeout=10)

    assert json.loads(preview("status").stdout)["changes"] == []
    assert preview("diff").stdout.strip() == "No file differences."
    assert preview("verify").returncode == 0
    assert json.loads(preview("managed").stdout)["lines"] == [".configfile"]
    for action in ("review", "incoming", "compare-online", "url", "github", "local",
                   "switch-local", "switch-url", "switch-github", "configure", "folder"):
        result = preview(action)
        assert result.returncode != 0
        assert "read-only" in result.stderr
    assert target.stat().st_mode & 0o777 == 0o666 & ~mask


def test_inline_diff_shows_home_changes_only_on_request_and_never_applies(home):
    repo = source(home)
    (repo / "dot_example").write_text("<b>new text</b>\n")
    (home / ".example").write_text("old text\n")
    lines = json.loads(run(home, "file-diff").stdout)["lines"]
    assert "-old text" in lines
    assert "+<b>new text</b>" in lines
    assert (home / ".example").read_text() == "old text\n"
    (home / ".example").write_text("<b>new text</b>\n")
    assert json.loads(run(home, "file-diff").stdout)["lines"] == []


def test_source_diff_separates_tracked_edits_from_untracked_names(home):
    repo = source(home)
    git = ["git", "-C", repo]
    subprocess.run([*git, "init", "-q"], check=True)
    (repo / "dot_example").write_text("first\n")
    subprocess.run([*git, "add", "dot_example"], check=True)
    (repo / "dot_example").write_text("second\n")
    (repo / "other").write_text("untracked content\n")
    lines = json.loads(run(home, "source-diff").stdout)["lines"]
    assert any("other" in line for line in lines)
    assert "+second" in lines
    assert "untracked content" not in str(lines)


def test_inline_diff_limits_large_previews(home):
    repo = source(home)
    (repo / "dot_example").write_text("line\n" * 1000)
    data = json.loads(run(home, "file-diff").stdout)
    assert data["truncated"]
    assert len(data["lines"]) <= 500


def test_inline_diff_keeps_edits_that_resemble_patch_headers(home):
    repo = source(home)
    (repo / "dot_example").write_text("++ added\n")
    (home / ".example").write_text("-- removed\n")
    lines = json.loads(run(home, "file-diff").stdout)["lines"]
    assert "File  .example" in lines
    assert "--- removed" in lines
    assert "+++ added" in lines
    assert not any(line.startswith("index ") for line in lines)


def test_managed_files_lists_relative_names_without_contents_or_changes(home):
    folder = source(home) / "dot_config/editor"
    folder.mkdir(parents=True)
    (folder / "settings file").write_text("personal settings")
    (folder / "run_setup.sh").write_text("#!/bin/sh\ntouch ~/ran\n")
    data = json.loads(run(home, "managed").stdout)
    assert data == {"lines": [".config/editor/settings file"]}
    assert not (home / ".config/editor").exists()
    assert not (home / "ran").exists()


def test_summary_groups_apps_without_paths_or_contents(home):
    repo = source(home)
    folder = repo / "dot_config/nvim"
    folder.mkdir(parents=True)
    (folder / "init.lua").write_text("a private value")
    (repo / "dot_zshrc").write_text("same")
    (home / ".zshrc").write_text("same")
    result = run(home, "summary")
    data = json.loads(result.stdout)
    assert data["managed"] == 2
    assert data["changed"] == 1
    assert data["groups"] == [
        {"name": "Neovim", "files": 1, "changed": 1},
        {"name": "Zsh", "files": 1, "changed": 0},
    ]
    assert data["remote"] is None
    for fragment in ("init.lua", ".zshrc", "a private value", str(home)):
        assert fragment not in result.stdout


def test_summary_distinguishes_scripts_and_protected_settings(home):
    repo = source(home)
    (repo / "run_setup.sh").write_text("#!/bin/sh\ntouch ~/ran\n")
    assert json.loads(run(home, "summary").stdout)["reason"] == "script"
    assert not (home / "ran").exists()
    (repo / "dot_config").mkdir()
    (repo / "dot_config/quickshell").write_text("conflict")
    assert json.loads(run(home, "summary").stdout)["reason"] == "protected"


@pytest.mark.parametrize("tracked", [True, False])
def test_remote_comparison_is_opt_in_and_read_only(home, tracked):
    repo = source(home)
    (repo / "dot_vimrc").write_text("saved")
    wrapper = home / "bin"
    wrapper.mkdir()
    tool = wrapper / "git"
    tool.write_text(f'''#!/bin/sh
case " $* " in
    *" for-each-ref "*) echo "{'* origin refs/heads/stable' if tracked else '*  '}" ;;
    *" remote get-url "*) echo https://github.com/example/settings.git ;;
    *" remote "*) echo origin ;;
    *" rev-parse "*) echo abc ;;
    *" status "*) exit 0 ;;
    *" ls-remote "*) echo "$*" >> "$HOME/queries"; printf 'abc\\t%s\\n' "{'refs/heads/stable' if tracked else 'HEAD'}" ;;
    *) echo "$*" >> "$HOME/other"; exit 1 ;;
esac
''')
    tool.chmod(0o755)
    path = f"{wrapper}:{os.environ['PATH']}"
    result = json.loads(run(home, "summary", path=path).stdout)
    assert result["remote"] == ("tracked" if tracked else "default")
    assert result["sourceName"] == "example/settings"
    assert not (home / "queries").exists()
    assert json.loads(run(home, "compare-online", path=path).stdout)["online"] == "same"
    assert (home / "queries").read_text().strip().endswith("origin " + ("refs/heads/stable" if tracked else "HEAD"))
    assert not (home / "other").exists()
    assert not (home / ".vimrc").exists()


def test_switch_keeps_original_source_and_config_until_confirmed(home):
    old = source(home)
    (old / "dot_vimrc").write_text("first")
    (home / ".vimrc").write_text("mine")
    new = home / "new settings"
    new.mkdir()
    (new / "dot_vimrc").write_text("second")
    config = home / ".config/chezmoi/chezmoi.toml"
    original = config.read_text() + '[data]\nname = "user"\n'
    config.write_text(original)
    for answer in ("\n", "TRUST\n\n"):
        assert run(home, "switch-local", f"{new}\n{answer}").returncode == 0
        assert config.read_text() == original
        assert status(home)["source"] == str(old)

    result = run(home, "switch-local", f"{new}\nTRUST\nSWITCH\n")
    assert result.returncode == 0, result.stderr
    assert status(home)["source"] == str(new)
    assert (old / "dot_vimrc").read_text() == "first"
    assert (home / ".vimrc").read_text() == "mine"
    assert '[data]\nname = "user"' in config.read_text()
    backup, = config.parent.glob("before-switch-*/chezmoi.toml")
    assert backup.read_text() == original
    assert backup.stat().st_mode & 0o077 == 0


def test_switch_after_first_connection_leaves_symlink_intact(home):
    first, second = home / "first", home / "second"
    for directory in [first, second]:
        directory.mkdir()
        (directory / "dot_zshrc").write_text(directory.name)
    assert run(home, "local", f"{first}\nTRUST\n").returncode == 0
    original = home / ".local/share/chezmoi"
    assert original.resolve() == first
    assert run(home, "switch-local", f"{second}\nTRUST\nSWITCH\n").returncode == 0
    assert original.resolve() == first
    assert status(home)["source"] == str(second)
    assert not (home / ".zshrc").exists()


def test_switch_refuses_to_rewrite_a_linked_configuration(home):
    old = source(home)
    config = home / ".config/chezmoi/chezmoi.toml"
    linked = home / "linked.toml"
    config.rename(linked)
    config.symlink_to(linked)
    original = linked.read_bytes()
    assert run(home, "switch-local", f"{old}\nTRUST\nSWITCH\n").returncode != 0
    assert linked.read_bytes() == original and config.is_symlink()


@pytest.mark.parametrize("tracked", [True, False])
def test_review_updates_only_clean_source_after_explicit_confirmation(home, tracked):
    repo = source(home)
    env = {"HOME": str(home), "PATH": os.environ["PATH"], "GIT_CONFIG_GLOBAL": "/dev/null"}

    def git(*args):
        return subprocess.check_output(["git", "-C", repo, *args], env=env, text=True).strip()

    git("clone", "--quiet", "--shared", "--no-checkout", "--single-branch", str(HELPER.parents[1]), ".")
    if subprocess.run(["git", "-C", repo, "rev-parse", "--verify", "HEAD^"], capture_output=True).returncode:
        pytest.skip("requires two revisions")
    tip = git("rev-parse", "HEAD")
    git("sparse-checkout", "init", "--cone")
    git("switch", "--quiet", "--no-track", "-c", "device", "HEAD^")
    if tracked:
        git("branch", "--set-upstream-to=origin/HEAD")
    before = git("rev-parse", "HEAD")
    assert run(home, "incoming", "y\n\n").returncode == 0
    assert git("rev-parse", "HEAD") == before
    (repo / "local").write_text("keep")
    assert run(home, "incoming", "y\nUPDATE\n").returncode == 0
    assert (repo / "local").read_text() == "keep"
    assert git("rev-parse", "HEAD") == before
    (repo / "local").rename(home / "local")
    result = run(home, "incoming", "y\nUPDATE\n")
    assert result.returncode == 0, result.stderr
    assert git("rev-parse", "HEAD") == tip
    assert (home / "local").read_text() == "keep"
    assert not (home / "README.md").exists()


def test_empty_source_offers_setup_without_removing_the_folder(home):
    empty = source(home)
    assert json.loads(run(home, "summary").stdout) == {"state": "unconfigured", "existing": True}
    assert empty.is_dir()


@pytest.mark.parametrize("case", ["same", "localEdits", "different", "ahead", "behind", "diverged", "offline"])
def test_online_result_does_not_hide_device_changes_or_fetch(home, case):
    repo = source(home)
    (repo / "dot_zshrc").write_text("saved")
    (home / ".zshrc").write_text("on device")
    ancestor = {"behind": 0, "different": 128}.get(case, 1)
    tool = home / "git"
    tool.write_text(f'''#!/bin/sh
case " $* " in
  *" status "*) {"echo '? local-edit'" if case == "localEdits" else "exit 0"} ;;
  *" for-each-ref "*) echo "* origin refs/heads/stable" ;;
  *" remote get-url "*) echo "https://token:secret@example.invalid/owner/name" ;;
  *" ls-remote "*) {"exit 1" if case == "offline" else "printf '%s\\trefs/heads/stable\\n' " + ("abc" if case in ("same", "localEdits") else "xyz")} ;;
  *" rev-parse "*) echo abc ;;
  *" --is-ancestor abc xyz "*) exit {ancestor} ;;
  *" --is-ancestor xyz abc "*) exit {0 if case == "ahead" else 1} ;;
  *) echo "$*" >> "$HOME/unexpected"; exit 1 ;;
esac
''')
    tool.chmod(0o755)
    result = run(home, "compare-online", path=f"{home}:{os.environ['PATH']}")
    data = json.loads(result.stdout)
    assert data["online"] == case
    assert data["changed"] == 1
    assert "secret" not in result.stdout and "token" not in result.stdout
    assert (home / ".zshrc").read_text() == "on device"
    assert not (home / "unexpected").exists()


@pytest.mark.parametrize("method,answer", [("github", "1"), ("url", "https://github.com/example/settings")])
def test_first_connection_gets_settings_without_applying_them(home, method, answer):
    fake = home / "bin"
    fake.mkdir()
    gh, git = fake / "gh", fake / "git"
    gh.write_text("""#!/bin/sh
if [ "$1" = repo ]; then
    echo '[{"nameWithOwner":"example/settings","url":"https://github.com/example/settings"}]'
fi
""")
    git.write_text("""#!/bin/sh
case " $* " in
    *" clone --no-checkout "*)
        for arg do target=$arg; done
        mkdir "$target" ;;
    *" ls-tree "*) printf 'dot_vimrc\\0' ;;
    *" checkout --quiet HEAD "*)
        while [ "$1" != "-C" ]; do shift; done
        echo saved > "$2/dot_vimrc" ;;
    *) exit 1 ;;
esac
""")
    for tool in [gh, git]:
        tool.chmod(0o755)
    (home / ".vimrc").write_text("mine")
    result = run(home, method, f"{answer}\nTRUST\n", path=f"{fake}:{os.environ['PATH']}")
    assert result.returncode == 0, result.stderr
    info = json.loads(run(home, "summary").stdout)
    assert info["changed"] == 1 and info["groups"][0]["name"] == "Vim"
    assert (home / ".vimrc").read_text() == "mine"


def test_restore_settings_to_fresh_home_and_repair_drift(home):
    if not shutil.which("script"):
        pytest.skip("needs a test terminal")
    saved = home / "saved"
    saved.mkdir()
    (saved / "dot_editorrc").write_text("theme=dark\n")
    fresh = home / "fresh"
    fresh.mkdir()
    assert run(fresh, "local", f"{saved}\nTRUST\n").returncode == 0
    target = fresh / ".editorrc"
    assert not target.exists()
    for attempt in range(2):
        if attempt:
            target.write_text("theme=light\n")
        result = subprocess.run(
            ["script", "-qec", f"{HELPER} review", "/dev/null"],
            env={"HOME": str(fresh), "TERM": "dumb", "PATH": os.environ["PATH"]},
            input="y\ny\n", text=True, capture_output=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout
        assert target.read_text() == "theme=dark\n"
        assert run(fresh, "verify").returncode == 0
