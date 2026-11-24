#!/usr/bin/env bash
# Install the pinned tools, re-apply the local npu-top patch and copy the skill.
# Safe to rerun. Works in Linux, macOS and Git Bash on Windows; needs uv.
#
# It does not touch ssh keys, inventories or the Claude MCP config: see README.
set -euo pipefail

NPU_TOP=https://github.com/mindie-agent/npu-top/releases/download/v0.3.0/npu_top-0.3.0-py3-none-any.whl
PROFILER="mindie-profiler @ git+https://github.com/mindie-agent/profiler@v0.5.0"

here=$(cd "$(dirname "$0")" && pwd)
command -v uv >/dev/null || { echo "install uv first: https://docs.astral.sh/uv/" >&2; exit 1; }

uv tool install --python 3.13 --force "$NPU_TOP"
uv tool install --python 3.13 --force "$PROFILER"

# Bound df/findmnt in npu-top's host probe: a hung NFS mount otherwise stalls
# the whole collection round.
probe=$(find "$(uv tool dir)/npu-top" -path '*/npu_top/probe.py' | head -1)
uv run --no-project --python 3.13 python "$here/patches/npu_top_probe_timeouts.py" "$probe"

skills=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills
mkdir -p "$skills"
rm -rf "$skills/ascend-remote-verify"
cp -R "$here/skills/ascend-remote-verify" "$skills/"
chmod +x "$skills/ascend-remote-verify/scripts/"*.sh
echo "skill installed to $skills/ascend-remote-verify"

cat <<'EOF'

Next (manual, see README):
  1. ssh keys and ~/.ssh/config for the NPU hosts
  2. npu-top inventory + `npu-top serve` running in the background
  3. claude mcp add --scope user npu-top -e MINDIE_TOP_URL=http://127.0.0.1:8788 -- npu-top mcp
EOF
