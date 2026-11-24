#!/usr/bin/env bash
# Put a local, unpushed branch into the container's checkout through a git bundle.
# Runs LOCALLY.
#
# usage: push_bundle.sh <local repo> <branch> [base]
#   base  a commit the container checkout already has (default upstream/main)
#
# env:   ASCEND_HOST       ssh host of the NPU machine (an alias from ~/.ssh/config)
#        ASCEND_CONTAINER  your own container on that host
#        REPO_DIR          checkout inside the container (default /vllm-workspace/vllm-ascend)
set -euo pipefail

repo=${1:?usage: push_bundle.sh <local repo> <branch> [base]}
branch=${2:?usage: push_bundle.sh <local repo> <branch> [base]}
base=${3:-upstream/main}
host=${ASCEND_HOST:?set ASCEND_HOST}
container=${ASCEND_CONTAINER:?set ASCEND_CONTAINER}
repo_dir=${REPO_DIR:-/vllm-workspace/vllm-ascend}

sha=$(git -C "$repo" rev-parse "$branch")
bundle=$(mktemp -d)/$branch.bundle
git -C "$repo" bundle create "$bundle" "$base..$branch"
echo "bundle $bundle  $branch=$sha"

ssh_opts=(-o BatchMode=yes -o ConnectTimeout=15)
remote=/tmp/$(basename "$bundle")
scp "${ssh_opts[@]}" "$bundle" "$host:$remote"
# The checkout must not carry uncommitted work: switching would drop it.
ssh "${ssh_opts[@]}" "$host" "docker cp $remote $container:$remote && docker exec $container bash -c '
    cd $repo_dir || exit 1
    if [ -n \"\$(git status --porcelain --untracked-files=no)\" ]; then
        echo \"uncommitted changes in $repo_dir; resolve them first\" >&2; git status --short; exit 1
    fi
    git fetch -q $remote refs/heads/$branch:refs/heads/$branch --force &&
    git switch -q $branch &&
    find . -name __pycache__ -type d -prune -exec rm -rf {} + &&
    echo container HEAD \$(git rev-parse HEAD)'"
echo "expected       $sha"
