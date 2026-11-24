#!/usr/bin/env bash
# Show who holds the NPUs on a host before taking any. Runs LOCALLY.
#
# usage: chips.sh [host]   (default $ASCEND_HOST)
# Prefer the npu-top MCP when it is configured; this is the fallback.
set -euo pipefail

host=${1:-${ASCEND_HOST:?set ASCEND_HOST or pass a host}}
ssh -o BatchMode=yes -o ConnectTimeout=15 "$host" '
    npu-smi info
    echo "== containers"
    docker ps --format "{{.Names}}\t{{.Status}}\t{{.Image}}"'
