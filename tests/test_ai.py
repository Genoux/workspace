import os
import subprocess
from pathlib import Path

import pytest

HELPER = Path(__file__).resolve().parents[1] / "bin/system-ai"


@pytest.fixture
def launch(tmp_path):
    tools = tmp_path / "tools"
    tools.mkdir()
    npm = tools / "npm"
    npm.write_text("""#!/bin/bash
echo "npm $*" >> "$HOME/calls"
mkdir -p "$HOME/.local/bin"
cp "$HOME/client" "$HOME/.local/bin/$PROVIDER"
""")
    npm.chmod(0o755)
    client = tmp_path / "client"
    client.write_text('#!/bin/bash\necho "${0##*/} $*" >> "$HOME/calls"\n')
    client.chmod(0o755)
    for command in ("mkdir", "cp"):
        (tools / command).symlink_to("/usr/bin/" + command)

    def run(provider, mode, answer=""):
        return subprocess.run(
            [HELPER, provider, mode], input=answer, capture_output=True, text=True,
            env={"HOME": str(tmp_path), "PATH": str(tools), "PROVIDER": provider},
        )

    return run


@pytest.mark.parametrize("provider,package,command", [
    ("claude", "@anthropic-ai/claude-code", "claude auth login"),
    ("codex", "@openai/codex", "codex login"),
    ("gemini", "@google/gemini-cli", "gemini"),
])
def test_install_only_once_when_accepted(launch, tmp_path, provider, package, command):
    assert launch(provider, "login", "y\n").returncode == 0
    assert launch(provider, "open").returncode == 0
    assert (tmp_path / "calls").read_text().strip().replace(" \n", "\n").splitlines() == [
        f"npm install --global --prefix {tmp_path}/.local {package}", command, provider,
    ]


def test_no_implicit_install_or_arbitrary_command(launch, tmp_path):
    assert launch("codex", "open", "\n").returncode == 0
    assert launch("codex", "open", "no\n").returncode == 0
    assert launch("other", "login", "y\n").returncode != 0
    assert launch("claude", "bad", "y\n").returncode != 0
    assert not (tmp_path / "calls").exists()


def test_chat_never_installs_or_exposes_the_prompt(launch, tmp_path):
    assert launch("codex", "chat", "y\n").returncode == 127
    assert not (tmp_path / "calls").exists()
    for provider in ("codex", "gemini", "claude"):
        client = tmp_path / "tools" / provider
        client.write_text('#!/bin/bash\necho "$*" >> "$HOME/calls"\n/bin/cat\n')
        client.chmod(0o755)
        prompt = "--help\nprivate $HOME text"
        result = launch(provider, "chat", prompt)
        assert result.returncode == 0 and result.stdout == prompt
    args = (tmp_path / "calls").read_text()
    assert "private" not in args
    assert "--sandbox read-only" in args
    assert "--approval-mode plan" in args
    assert "--tools " in args
