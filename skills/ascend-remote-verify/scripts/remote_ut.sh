#!/usr/bin/env bash
# Run cpu_ut.sh in the container on both vLLM lanes and print the summaries.
# Runs LOCALLY.
#
# usage: remote_ut.sh <test file>...
# env:   ASCEND_HOST, ASCEND_CONTAINER   as for push_bundle.sh
#        VLLM_MAIN_SRC                   vLLM source for the main lane, inside the container
#        LOG_DIR                         log directory inside the container (default /tmp/ut-logs)
set -euo pipefail

[ $# -gt 0 ] || { echo "usage: remote_ut.sh <test file>..." >&2; exit 2; }
host=${ASCEND_HOST:?set ASCEND_HOST}
container=${ASCEND_CONTAINER:?set ASCEND_CONTAINER}
main_src=${VLLM_MAIN_SRC:?set VLLM_MAIN_SRC}
logs=${LOG_DIR:-/tmp/ut-logs}
here=$(cd "$(dirname "$0")" && pwd)

ssh_opts=(-o BatchMode=yes -o ConnectTimeout=15)
scp "${ssh_opts[@]}" "$here/cpu_ut.sh" "$host:/tmp/cpu_ut.sh"
ssh "${ssh_opts[@]}" "$host" "docker cp /tmp/cpu_ut.sh $container:/tmp/cpu_ut.sh && docker exec $container bash -c '
    mkdir -p $logs
    VLLM_MAIN_SRC=$main_src bash /tmp/cpu_ut.sh main $* > $logs/main.log 2>&1
    bash /tmp/cpu_ut.sh release $* > $logs/release.log 2>&1
    for lane in main release; do
        echo \"== \$lane (full log: $logs/\$lane.log)\"
        head -2 $logs/\$lane.log
        grep -E \"^(FAILED|ERROR) \" $logs/\$lane.log | head -20
        tail -2 $logs/\$lane.log
    done'"
