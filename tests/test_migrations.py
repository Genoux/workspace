import os
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]
RECORD_BOOT_LOADER = next((REPO / "migrations").glob("*-record-boot-loader.sh"))


@pytest.fixture
def run_boot_migration(tmp_path):
    config = tmp_path / "config"
    config.mkdir()
    stubs = tmp_path / "stubs"
    stubs.mkdir()

    def run(host_conf, limine):
        (config / "host.conf").write_text(host_conf)
        stub = stubs / "limine-mkinitcpio"
        if limine:
            stub.write_text("#!/bin/sh\n")
            stub.chmod(0o755)
        elif stub.exists():
            stub.unlink()
        env = {**os.environ, "DOTFILES_CONFIG": str(config), "PATH": f"{stubs}:/usr/bin:/bin"}
        subprocess.run(["bash", "-euo", "pipefail", str(RECORD_BOOT_LOADER)], env=env, check=True)
        return (config / "host.conf").read_text()

    return run


def test_limine_install_gets_the_boot_key(run_boot_migration):
    assert run_boot_migration("ROLE=laptop\n", limine=True) == "ROLE=laptop\nBOOT=limine\n"


def test_other_boot_loaders_get_no_key(run_boot_migration):
    assert run_boot_migration("ROLE=workstation\n", limine=False) == "ROLE=workstation\n"


def test_an_existing_boot_key_is_left_alone(run_boot_migration):
    assert run_boot_migration("BOOT=other\n", limine=True) == "BOOT=other\n"
