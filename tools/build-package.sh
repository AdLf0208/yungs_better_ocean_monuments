#!/usr/bin/env bash
# Rebuild the delivered content .hmod deterministically. The licence texts
# travel inside the package as content (data/betteroceanmonuments/licence/),
# written by tools/apply_patches.py, so no post-build injection is needed and
# the archive is exactly the one the hosted workflow builds and checks.
set -euo pipefail
PORT=$(cd "$(dirname "$0")/.." && pwd)
cd "$PORT/content"
cargo horizon-mod build
raw1=$(sha256sum target/horizon-mod/betteroceanmonuments.hmod | cut -d' ' -f1)
cargo horizon-mod build
raw2=$(sha256sum target/horizon-mod/betteroceanmonuments.hmod | cut -d' ' -f1)
echo "raw build sha run1=$raw1 run2=$raw2"
[ "$raw1" = "$raw2" ] || { echo "non-reproducible raw build" >&2; exit 1; }
cp target/horizon-mod/betteroceanmonuments.hmod "$PORT/betteroceanmonuments.hmod"
cd "$PORT"
python3 - <<'PY'
import hashlib, zipfile
from pathlib import Path
p = Path('betteroceanmonuments.hmod')
with zipfile.ZipFile(p) as z:
    entries = len(z.infolist())
    names = z.namelist()
missing = [n for n in ('data/betteroceanmonuments/licence/copying.txt',
                      'data/betteroceanmonuments/licence/notice.txt') if n not in names]
if missing:
    raise SystemExit(f'licence texts missing from the package: {missing}')
print(f'size={p.stat().st_size}')
print(f'entries={entries}')
print('sha256=' + hashlib.sha256(p.read_bytes()).hexdigest())
PY
