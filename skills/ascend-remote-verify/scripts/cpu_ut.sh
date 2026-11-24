#!/usr/bin/env bash
# Run selected vllm-ascend UT files in CPU-mock mode, the way CI's cpu-ut job does.
# Runs INSIDE the container.
#
# usage: cpu_ut.sh <lane> <test file>...
#   lane  release  the vLLM installed in the image
#         main     the vLLM source at $VLLM_MAIN_SRC (the commit in
#                  .github/vllm-main-verified.commit)
#
# env:   REPO_DIR       vllm-ascend checkout (default /vllm-workspace/vllm-ascend)
#        VLLM_MAIN_SRC  vLLM source tree for the main lane
set -uo pipefail

lane=${1:?usage: cpu_ut.sh <release|main> <test file>...}
shift
[ $# -gt 0 ] || { echo "name the test files; never run the whole tests/ut" >&2; exit 2; }
cd "${REPO_DIR:-/vllm-workspace/vllm-ascend}" || exit 2

# tests/ut/conftest.py mocks torch_npu only when `npu-smi info` fails. CI runs
# without an NPU; inside an NPU container a failing stub gives the same mocks.
fake=/tmp/fake_npu_smi
mkdir -p "$fake" && printf '#!/bin/sh\nexit 1\n' > "$fake/npu-smi" && chmod +x "$fake/npu-smi"

if [ "$lane" = main ]; then
    : "${VLLM_MAIN_SRC:?set VLLM_MAIN_SRC to the vLLM source for the main lane}"
    # Prepend, never replace: CANN's `acl` module is found through the
    # PYTHONPATH that set_env.sh exports. A non-release version string keeps
    # vllm_version_is("0.33.0") branches from firing.
    export PYTHONPATH="$VLLM_MAIN_SRC:${PYTHONPATH:-}" VLLM_VERSION=${VLLM_VERSION:-0.33.1}
elif [ "$lane" != release ]; then
    echo "unknown lane: $lane" >&2; exit 2
fi

echo "lane=$lane HEAD=$(git rev-parse HEAD)"
python -c "import vllm; print('vllm', vllm.__version__, vllm.__file__)"
PATH="$fake:$PATH" TORCH_DEVICE_BACKEND_AUTOLOAD=0 python -m pytest -p no:cacheprovider -q -rfE "$@"
echo "PYTEST_EXIT=$?"
