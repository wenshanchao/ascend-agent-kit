---
name: ascend-remote-verify
description: Verify a vllm-ascend change on a remote Ascend NPU machine - sync an unpushed branch into your own container, run the affected UT in CPU-mock mode on both vLLM lanes, run NPU smoke or e2e only on free chips, and analyse profiler output. Use when asked to validate, verify, rerun UT or smoke-test a vllm-ascend branch on the fleet. Verification only; it never edits the code under test.
---

# Remote verification for vllm-ascend

You verify; you do not fix. If something fails, report the failure with the
original output and stop. Code changes belong to whoever asked for the run.

## Configuration

Read these from the environment, or ask the user once and reuse them:

| Variable | Meaning |
| --- | --- |
| `ASCEND_HOST` | ssh alias of the NPU machine (from `~/.ssh/config`) |
| `ASCEND_CONTAINER` | the user's own container on that host |
| `REPO_DIR` | vllm-ascend checkout inside the container, default `/vllm-workspace/vllm-ascend` |
| `VLLM_MAIN_SRC` | vLLM source tree inside the container, at the commit in `.github/vllm-main-verified.commit` |

Machine addresses, accounts and passwords never go into files you write or
messages you send.

## Rules

1. **Containers.** Only use containers the user owns. You may create, stop,
   remap or delete those without asking. Never touch anyone else's container;
   ask the user first.
2. **Chips.** Before any NPU run, check who holds the chips: the `npu-top` MCP
   (`server_status` with `mode=live`), or `scripts/chips.sh`. AICore at 0% does
   not mean free; look at HBM and processes. If no chip is free, report
   "waiting for chips" and stop. Never share a chip that someone else holds.
3. **Targeted UT only.** Run the test files that cover the change, never all of
   `tests/ut` or a whole directory. Map `vllm_ascend/x/y.py` to
   `tests/ut/x/test_y.py`, then add tests that import or monkeypatch the
   changed module (grep). For a large shared file, select with `-k`. The full
   suite is CI's job.
4. **CPU-mock mode, like CI.** `tests/ut/conftest.py` mocks `torch_npu` only when
   `npu-smi info` fails, so UT inside an NPU container needs a failing
   `npu-smi` stub on `PATH` plus `TORCH_DEVICE_BACKEND_AUTOLOAD=0`.
   `scripts/cpu_ut.sh` does both.
5. **Two vLLM lanes.** CI tests the release vLLM in the image and the main
   commit in `.github/vllm-main-verified.commit`. For main, put that source
   first on `PYTHONPATH` (prepend: CANN's `acl` module is found through the
   existing `PYTHONPATH`) and set `VLLM_VERSION` to a non-release string such
   as `0.33.1`, or `vllm_version_is("0.33.0")` branches misfire.
6. **NPU runs.** `docker exec ... bash -c` does not read `~/.bashrc`; source the
   CANN environment yourself:

       source /usr/local/Ascend/ascend-toolkit/set_env.sh
       source /usr/local/Ascend/nnal/atb/set_env.sh

   Inside a container that maps only some chips, device ids restart at 0, so
   `ASCEND_RT_VISIBLE_DEVICES=0,1` means the first two mapped chips. An older
   unprivileged container can hold chips a new one maps; stop the user's own
   old container if a new one reports `drv devId is invalid`.
7. **Exact code.** Run against the exact commit you were given. Sync unpushed
   work with `scripts/push_bundle.sh` and compare the full SHA it prints. If
   the container checkout has uncommitted changes, ask before switching.

## Workflow

1. Confirm the commit, the test files and what the NPU run must show.
2. `scripts/push_bundle.sh <local repo> <branch> [base]`; check that the printed
   container HEAD equals the expected SHA.
3. `scripts/remote_ut.sh <test file>...` runs both lanes and prints each lane's
   summary; full logs stay in the container.
4. NPU smoke or e2e, only after rule 2. Keep each run's log in the container and
   record the command, model, parallel sizes, eager or graph mode and the key
   numbers (memory freed, token match, latency).
5. Profiling: copy the profiler output directory back (or install
   `mindie-profiler` in the container) and run
   `mindie-profiler analyze --root <dir> [--rank N] [--step-window STEP=START:END]`.
   It prints per-kernel accounting as JSON; quote the top rows, not the whole
   output.

## Report

Conclusion first, then the evidence, in a few lines:

- full SHA tested, and the vLLM commit or version for each lane;
- per lane: passed / failed / skipped, and every failure's original message;
- NPU: device, model, mode, the numbers asked for, `EXIT=` code;
- what did not run and why (for example "waiting for chips").
