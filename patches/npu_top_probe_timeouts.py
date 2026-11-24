"""Bound df and findmnt in npu-top 0.3.0's host probe with `timeout 5`.

A hung NFS mount makes both commands block, and with them the whole collection
round. The installed files may use CRLF, so this edits bytes in place instead
of using `patch`. Safe to rerun.

usage: python npu_top_probe_timeouts.py <path to npu_top/probe.py>
"""

import sys
from pathlib import Path

EDITS = (
    (b"; df -P -B1 ", b"; timeout 5 df -P -B1 "),
    (b"then findmnt -J ", b"then timeout 5 findmnt -J "),
)


def main(path: Path) -> int:
    data = path.read_bytes()
    changed = data
    for old, new in EDITS:
        if new in changed:
            continue
        if changed.count(old) != 1:
            print(f"{path}: expected exactly one {old!r}; npu-top changed, update this script", file=sys.stderr)
            return 1
        changed = changed.replace(old, new)
    if changed == data:
        print(f"{path}: already patched")
    else:
        path.write_bytes(changed)
        print(f"{path}: patched")
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1])))
