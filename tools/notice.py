#!/usr/bin/env python3
"""Put the licence notices inside a content `.hmod`, so a downloaded copy carries them.

Historical for betteroceanmonuments: 0.2.0/0.2.1 were delivered with root
notices injected by this tool. Since 0.2.2 the licence texts are written into
the content tree instead (`data/betteroceanmonuments/licence/`, by
tools/apply_patches.py), because the hosted pipeline's package artifact is the
delivered archive and a post-build injection would make the delivered bytes
differ from the artifact the workflow built, checked and uploaded.

A `.hmod` is the deliverable of a content port; the repository's `LICENSE` (and
`LICENSE-NOTICE.md`/`COPYING`) does not travel with it by itself. The content
loader reads only `horizon-mod.toml`, `assets/` and `data/`
(`horizon_mods::Content::read`), so a notice file at the archive root is shipped
and never interpreted.

The rewritten archive is deterministic: every entry gets the same fixed date and
mode, entries keep the build's order, and the notices are appended in a fixed
order. Two runs over the same build give the same bytes and the same SHA-256.

    python3 tools/notice.py betteroceanmonuments.hmod
"""
import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NOTICES = ('LICENSE', 'LICENSE-NOTICE.md')
DATE = (2026, 1, 1, 0, 0, 0)


def inject(path: Path) -> dict:
    with zipfile.ZipFile(path) as archive:
        entries = [(info.filename, archive.read(info.filename)) for info in archive.infolist()]
    names = {name for name, _ in entries}
    added = []
    for notice in NOTICES:
        source = ROOT / notice
        if source.is_file() and notice not in names:
            entries.append((notice, source.read_bytes()))
            added.append(notice)
    with zipfile.ZipFile(path, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
        for name, content in entries:
            info = zipfile.ZipInfo(name, DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, content)
    return dict(file=str(path), size=path.stat().st_size, added=added,
                entries=len(entries),
                sha256=hashlib.sha256(path.read_bytes()).hexdigest())


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('usage: tools/notice.py <mod>.hmod')
    result = inject(Path(sys.argv[1]))
    print(f"{result['file']} size={result['size']} sha256={result['sha256']} "
          f"entries={result['entries']} added={','.join(result['added']) or 'none'}")
