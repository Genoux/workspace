import hashlib
import subprocess
from pathlib import Path

ISO = Path(__file__).resolve().parents[1] / "installer/iso"


def run(tmp_path, script, success=True):
    result = subprocess.run(
        ["bash", "-euo", "pipefail", "-c", f'source "{ISO}/sources.sh"\n' + script],
        cwd=tmp_path, capture_output=True, text=True,
    )
    assert (result.returncode == 0) == success, result.stderr


def test_offhand_uses_matching_checkout_only_for_affected_version(tmp_path):
    recipe = tmp_path / "PKGBUILD"
    original = 'install "$srcdir/$srcname/packaging/70-offhand.rules"'
    recipe.write_text("pkgver=0.8.1\n" + original)
    run(tmp_path, "prepare_offhand .", success=False)
    (tmp_path / "packaging").mkdir()
    (tmp_path / "packaging/70-offhand.rules").write_text("rule")
    run(tmp_path, "prepare_offhand .")
    assert "$startdir/packaging/70-offhand.rules" in recipe.read_text()
    recipe.write_text("pkgver=0.8.2\n" + original)
    run(tmp_path, "prepare_offhand .")
    assert original in recipe.read_text()


def icons(tmp_path):
    digest = hashlib.sha256(b"icons").hexdigest()
    recipe = tmp_path / "recipe"
    recipe.mkdir()
    (recipe / ".SRCINFO").write_text(
        "source = https://ghfast.top/https://github.com/vinceliuice/"
        "MacTahoe-icon-theme/archive/refs/tags/2026-09-10.tar.gz\n"
        f"sha256sums = {digest}\n"
    )
    (tmp_path / "yay").mkdir()
    return tmp_path / "cache" / digest


def test_icons_reuse_verified_source_offline(tmp_path):
    cached = icons(tmp_path)
    archive = tmp_path / "yay/2026-09-10.tar.gz"
    archive.write_bytes(b"icons")
    command = "curl() { exit 1; }; prepare_icons recipe cache yay"
    run(tmp_path, command)
    assert cached.read_bytes() == b"icons"
    archive.unlink()
    (tmp_path / "recipe" / archive.name).unlink()
    run(tmp_path, command)
    assert (tmp_path / "recipe" / archive.name).read_bytes() == b"icons"


def test_icons_reject_bad_download_and_repair_corrupt_cache(tmp_path):
    cached = icons(tmp_path)
    cached.parent.mkdir()
    cached.write_bytes(b"broken")
    command = """
    curl() {
        [[ "$4" == https://github.com/vinceliuice/* ]] || exit 1
        printf %s "$payload" > "$6"
    }
    prepare_icons recipe cache yay
    """
    run(tmp_path, "payload=bad\n" + command, success=False)
    assert cached.read_bytes() == b"broken"
    (tmp_path / "recipe/2026-09-10.tar.gz").unlink()
    run(tmp_path, "payload=icons\n" + command)
    assert cached.read_bytes() == b"icons"


def test_resume_only_restores_matching_complete_stages(tmp_path):
    command = """
    repo_dir=$PWD/repo
    work=$PWD/work
    checkpoint=$PWD/checkpoint
    key=release
    ISO_RESUME=true
    sudo() { "$@"; }
    step() { :; }
    release_chroot() { :; }
    mkdir repo work
    echo package >repo/app
    ln -s app repo/index
    save_stage built
    echo partial >repo/incomplete
    if ISO_RESUME=false restore_stage built; then exit 1; fi
    if key=other restore_stage built; then exit 1; fi
    test -e repo/incomplete
    restore_stage built
    test ! -e repo/incomplete
    test "$(cat repo/index)" = package
    save_stage indexed
    ln -sfn other checkpoint/indexed/index
    if restore_stage indexed; then exit 1; fi
    touch checkpoint/built/extra
    if restore_stage built; then exit 1; fi
    rm checkpoint/built/extra
    echo broken >checkpoint/built/app
    if restore_stage built; then exit 1; fi
    """
    run(tmp_path, f'source "{ISO}/checkpoints.sh"\n' + command)
