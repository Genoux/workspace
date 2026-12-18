import hashlib
import shutil
import subprocess
from pathlib import Path

import pytest

ISO = Path(__file__).resolve().parents[1] / "installer/iso"


def run(tmp_path, script, success=True):
    result = subprocess.run(
        ["bash", "-euo", "pipefail", "-c", f'source "{ISO}/sources.sh"\n' + script],
        cwd=tmp_path, capture_output=True, text=True,
    )
    assert (result.returncode == 0) == success, result.stderr


def test_empty_custom_manifest_needs_no_github_access(tmp_path):
    run(tmp_path, 'gh() { touch contacted; exit 1; }; prepare_custom_repos custom </dev/null >built')
    assert not (tmp_path / "contacted").exists()
    assert (tmp_path / "built").read_text() == ""


def test_iso_uses_public_recipe_unchanged_and_records_its_revision(tmp_path):
    recipe = "pkgver=1.2.3\nsha256sums=('upstream')\n"
    (tmp_path / "PKGBUILD").write_text(recipe)
    command = """
    gh() {
        case "$2" in
            view) echo "$private" ;;
            clone) mkdir -p "$4"; cp PKGBUILD "$4/" ;;
            *) exit 1 ;;
        esac
    }
    git() { [[ "$*" == "-C custom/editor rev-parse HEAD" ]] && echo revision; }
    echo owner/editor | prepare_custom_repos custom >built
    """
    run(tmp_path, "private=true;" + command, success=False)
    assert not (tmp_path / "custom").exists()
    run(tmp_path, "private=false;" + command)
    assert (tmp_path / "custom/editor/PKGBUILD").read_text() == recipe
    assert (tmp_path / "built").read_text() == "owner/editor revision\n"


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


def test_verification_requires_both_boot_entries_and_guest_signal(tmp_path):
    image = tmp_path / "test,offline.iso"
    image.write_bytes(b"test image")
    catalog = tmp_path / "xorriso"
    catalog.write_text('#!/bin/bash\necho "El Torito boot img : 1 BIOS y none"\n')
    guest = tmp_path / "qemu-system-x86_64"
    guest.write_text("#!/bin/bash\nexit 1\n")
    catalog.chmod(0o755)
    guest.chmod(0o755)
    # Replace the OVMF template path for hosts without firmware.
    script = (ISO / "verify.sh").read_text()
    (tmp_path / "verify.sh").write_text(
        script.replace("/usr/share/edk2/x64/OVMF_VARS.4m.fd", "/dev/null")
    )
    verify = 'PATH="$PWD:$PATH" bash verify.sh test,offline.iso'
    run(tmp_path, verify, success=False)
    with catalog.open("a") as stream:
        stream.write('echo "El Torito boot img : 2 UEFI y none"\n')
    run(tmp_path, verify, success=False)
    checksum = tmp_path / "test,offline.iso.sha256"
    assert not checksum.exists()
    guest.write_text("""#!/bin/bash
printf '%s\\n' "$@" >boot-args
for argument; do
    case $argument in
        file,id=test,path=*) echo installer-ready >"${argument#*path=}" ;;
    esac
done
exec sleep 30
""")
    payload = tmp_path / "verify-payload.sh"
    payload.write_text('#!/bin/bash\necho "$2" > checked-version\nexit 1\n')
    payload.chmod(0o755)
    run(tmp_path, verify + " --release 2026.12.17.1 .", success=False)
    assert (tmp_path / "checked-version").read_text().strip() == "2026.12.17.1"
    assert not checksum.exists()
    run(tmp_path, verify)
    assert checksum.read_text().split() == [hashlib.sha256(image.read_bytes()).hexdigest(), image.name]
    args = (tmp_path / "boot-args").read_text().splitlines()
    assert args[args.index("-nic") + 1] == "none"
    assert "-cdrom" not in args
    drives = [v for k, v in zip(args, args[1:]) if k == "-drive" and "if=pflash" not in v]
    assert len(drives) == 1
    media = dict(field.split("=", 1) for field in drives[0].replace(",,", "\0").split(","))
    assert media["file"].replace("\0", ",") == str(image)
    assert media["readonly"] == "on" and media["format"] == "raw"
    devices = [v.split(",") for k, v in zip(args, args[1:]) if k == "-device"]
    assert any(d[0] == "virtio-scsi-pci" for d in devices)
    assert any(d[0] == "scsi-cd" and f'drive={media["id"]}' in d for d in devices)
    image.write_bytes(b"damaged")
    run(tmp_path, verify, success=False)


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


def test_release_payload_checks_the_embedded_tree_installer_and_dev_files(tmp_path):
    for tool in ("xorriso", "mksquashfs", "unsquashfs"):
        if not shutil.which(tool):
            pytest.skip(f"{tool} is not installed")
    source = tmp_path / "source"
    source.mkdir()
    root = tmp_path / "root"
    installer = root / "root/installer"
    installer.mkdir(parents=True)
    for name in ("install.sh", "ui.sh", "start.sh", "logo.txt", "answers.example", "pacman-offline.conf"):
        shutil.copyfile(ISO.parent / name, installer / name)
    arch = tmp_path / "image/arch/x86_64"
    arch.mkdir(parents=True)
    iso = tmp_path / "fixture.iso"
    version = "2026.12.17.1"

    def git(*args):
        subprocess.run(["git", "-C", source, "-c", "user.name=test", "-c", "user.email=test@example.invalid",
                        "-c", "commit.gpgsign=false", *args], check=True)

    def verify(expected_error=None):
        filesystem = arch / "airootfs.sfs"
        subprocess.run(["mksquashfs", root, filesystem, "-noappend", "-quiet", "-processors", "1"], check=True)
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-o", iso, tmp_path / "image"], check=True)
        result = subprocess.run(
            [ISO / "verify-payload.sh", iso, version, source], text=True, capture_output=True,
        )
        if expected_error:
            assert result.returncode != 0
            assert expected_error in result.stderr, result.stderr
        else:
            assert result.returncode == 0, result.stderr

    git("init", "-q")
    (source / ".gitignore").write_text("workspace\n")
    (source / "workspace").write_text("release")
    git("add", "-f", ".gitignore", "workspace")
    git("commit", "-qm", "test: create a release fixture")
    git("tag", version)
    bundle = root / "root/dotfiles.bundle"
    flat = tmp_path / "flat"
    flat.mkdir()
    shutil.copyfile(source / ".gitignore", flat / ".gitignore")
    shutil.copyfile(source / "workspace", flat / "workspace")
    subprocess.run(["bash", ISO / "bundle.sh", flat, version, bundle], check=True)
    subject = subprocess.check_output(["git", "-C", flat, "log", "-1", "--format=%s"], text=True)
    assert subject.strip() == f"build(iso): bundle workspace {version}"
    verify()
    key = root / "root/.ssh/authorized_keys"
    key.parent.mkdir()
    key.touch()
    verify("development")
    key.unlink()
    (installer / "ui.sh").write_text("old installer")
    verify("ui.sh")
    shutil.copyfile(ISO.parent / "ui.sh", installer / "ui.sh")
    (source / "workspace").write_text("different release")
    git("commit", "-qam", "test: change the release fixture")
    git("tag", "-f", version)
    verify("tree")
    git("bundle", "create", bundle, "HEAD", "--tags")
    verify("history")


def test_zsh_payload_uses_only_pinned_trees(tmp_path):
    pin = "a" * 40
    manifest = tmp_path / "plugins"
    manifest.write_text(f"ohmyzsh:https://github.com/example/core.git#{pin}\n"
                        f"demo:https://github.com/example/demo.git#{pin}\n")
    run(tmp_path, """
git() {
    case " $* " in
        *" archive "*) touch oh-my-zsh.sh demo.plugin.zsh; tar -cf - oh-my-zsh.sh demo.plugin.zsh ;;
        *" fetch "*) exit 1 ;;
    esac
}
prepare_zsh plugins cache payload
""")
    assert (tmp_path / "payload/oh-my-zsh.sh").exists()
    assert (tmp_path / "payload/custom/plugins/demo/demo.plugin.zsh").exists()
    for bad in ("demo:https://github.com/example/demo.git#HEAD",
                "../escape:https://github.com/example/demo.git#" + pin,
                "demo:file:///home/user/private#" + pin):
        manifest.write_text(bad + "\n")
        run(tmp_path, 'git() { return 0; }; prepare_zsh plugins cache payload', success=False)
