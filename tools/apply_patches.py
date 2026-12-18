#!/usr/bin/env python3
"""Assemble the delivered content root from a fresh carry plus the port's patches.

The carry (`horizon-port-pack carry work --resources …/26.3 betteroceanmonuments`)
writes `work/mods/betteroceanmonuments/carry/{assets,data}` and a report; it
deletes that tree on every run, so nothing hand-edited may live there. This
script copies the carry into `content/` and then applies the decisions the
raw carry cannot make, each proved in `notes.md`:

1. `patches/data/betteroceanmonuments/worldgen/processor_list/main.json` — the mod's ten Java structure processors
   carried as the game's own processor types (`horizon:flood_air`,
   `horizon:waterlog`, `horizon:keep_world_block`, `horizon:pick`,
   `horizon:yung_pillar`, `minecraft:rule`). The carry at the pin drops every
   `betteroceanmonuments:` processor type (its `processors_dropped` lists all
   ten), which would leave an empty list and a dry, undecorated monument.
2. `patches/data/c/tags/worldgen/biome/deep_ocean.json` — the `#c:deep_ocean`
   convention tag the jar's biome tag names with `"required": false`. 26.3
   ships no `data/c/tags`; declaring it keeps the mod's compatibility intent
   without changing the vanilla-based start set.
3. `patches/data/betteroceanmonuments/worldgen/structure/ocean_monument.json` —
   the guardian spawn override's 1.21.1 `minCount`/`maxCount` converted to
   26.3's `count` (`minecraft:uniform` 1..3). At the pin the game reads spawn
   overrides from every namespace, but `parse_entries` ignores `minCount`/
   `maxCount`, so the raw carry would spawn one guardian at a time.
4. `patches/data/minecraft/tags/worldgen/biome/required_ocean_monument_surrounding.json` —
   the mod's `DisableVanillaMonumentsMixin` (config default `disableVanillaMonuments
   = true`) carried as a tag override: `replace: true` with no values. The game's
   Monument start branch requires every quart cell around the start to be in
   that tag (`horizon-world/src/worldgen/structure/start.rs:440-441,1510`), so an
   empty tag makes no vanilla monument start and `/locate` cannot find one.
   Vanilla tags are the one vanilla-namespace surface a content mod may ship
   ("... or to vanilla and convention (c) tags" from the package check).
   A `worldgen/structure_set` override is NOT the route even though the pin's
   generator would read it (`overrides.rs`): the package check refuses any
   non-tag vanilla data file, measured on the hosted run 50305173984:
   `error: data/minecraft/worldgen/structure_set/ocean_monuments.json: a mod adds
   files in its own namespaces ... or to vanilla's atlases`. The has_structure
   biome tag is also the wrong tag: the Monument branch never reads it.

The licence texts also travel **inside** the package
(`data/betteroceanmonuments/licence/{copying,notice}.txt`, the betterstrongholds
pattern): the hosted pipeline's package artifact is the delivered archive, and a
root-level notice injected after the build would make the delivered bytes differ
from the artifact the workflow built, checked and uploaded.

The jar's `data/yungsapi/tags/worldgen/structure/remove_magma_feature_in.json`
is **not** shipped: `yungsapi` is YUNG's API's namespace (a library that maps to
no Horizon API), the file is inert without that API's code, and two packs cannot
own one namespace. It is kept in `patches/outside/` as the evidence.

    python3 tools/apply_patches.py [--check]
"""

from __future__ import annotations

import filecmp
import json
import shutil
import sys
from pathlib import Path

PORT = Path(__file__).resolve().parent.parent
CONTENT = PORT / "content"
CARRY = PORT / "work" / "mods" / "betteroceanmonuments" / "carry"
PATCHES = PORT / "patches"
NS = "betteroceanmonuments"

MANIFEST = """\
# Carried over from YungsBetterOceanMonuments-1.21.1-NeoForge-4.1.2.jar
# (LGPL-3.0-only). Worldgen only: no code.
id = "betteroceanmonuments"
name = "YUNG's Better Ocean Monuments"
version = "0.2.2"
api = "0.2"
side = "both"
capabilities = ["registries"]
"""


def sync_tree(src: Path, dst: Path, skip: tuple[str, ...] = ()) -> int:
    """Copy ``src`` over ``dst`` and delete what the carry no longer produces."""
    copied = 0
    if dst.exists():
        shutil.rmtree(dst)
    for path in sorted(src.rglob("*")):
        if path.is_dir():
            continue
        rel = path.relative_to(src)
        if any(rel.as_posix() == s or rel.as_posix().startswith(s + "/") for s in skip):
            continue
        target = dst / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
        copied += 1
    return copied


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def apply() -> None:
    copied = sync_tree(CARRY / "assets", CONTENT / "assets")
    copied += sync_tree(CARRY / "data", CONTENT / "data", skip=("yungsapi",))
    write(CONTENT / "horizon-mod.toml", MANIFEST)
    # The processors, the tags and the spawn override live under patches/data
    # in the shape the package needs, so one copy carries them all.
    patched = 0
    for path in sorted((PATCHES / "data").rglob("*.json")):
        rel = path.relative_to(PATCHES / "data")
        target = CONTENT / "data" / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
        patched += 1
    print(f"data patches written: {patched}")
    licence_dir = CONTENT / "data" / NS / "licence"
    licence_dir.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(PORT / "LICENSE", licence_dir / "copying.txt")
    shutil.copyfile(PORT / "LICENSE-NOTICE.md", licence_dir / "notice.txt")
    print("licence texts written inside the package: data/%s/licence/{copying,notice}.txt" % NS)
    outside = PATCHES / "outside" / "yungsapi" / "tags" / "worldgen" / "structure"
    outside.mkdir(parents=True, exist_ok=True)
    source = CARRY / "data" / "yungsapi" / "tags" / "worldgen" / "structure" / "remove_magma_feature_in.json"
    if source.is_file():
        shutil.copyfile(source, outside / source.name)
    print(f"content assembled: {copied} carried files + the manifest and {patched} patches")


def problems() -> list[str]:
    out: list[str] = []
    if not (CONTENT / "horizon-mod.toml").is_file():
        return ["content/horizon-mod.toml is missing"]
    processors = json.loads(
        (CONTENT / "data" / NS / "worldgen" / "processor_list" / "main.json").read_text()
    )["processors"]
    kinds = [p["processor_type"] for p in processors]
    if any(k.startswith("betteroceanmonuments:") for k in kinds):
        out.append("a Java processor type is still in the list")
    for required in ("horizon:flood_air", "horizon:waterlog", "horizon:keep_world_block"):
        if required not in kinds:
            out.append(f"{required} missing from the processor list")
    if kinds.count("horizon:pick") != 7:
        out.append(f"expected 7 horizon:pick processors, found {kinds.count('horizon:pick')}")
    if kinds.count("minecraft:rule") != 2:
        out.append(f"expected 2 minecraft:rule processors, found {kinds.count('minecraft:rule')}")
    if "horizon:yung_pillar" not in kinds:
        out.append("horizon:yung_pillar (the leg processor) missing")
    structure = json.loads(
        (CONTENT / "data" / NS / "worldgen" / "structure" / "ocean_monument.json").read_text()
    )
    overrides = structure.get("spawn_overrides") or {}
    spawns = (overrides.get("monster") or {}).get("spawns") or []
    if not spawns or any(
        "count" not in spawn or "minCount" in spawn or "maxCount" in spawn for spawn in spawns
    ):
        out.append("the guardian spawn override still uses 1.21.1 minCount/maxCount (26.3 reads count)")
    count = (spawns[0].get("count") if spawns else None)
    if count != {"type": "minecraft:uniform", "min_inclusive": 1, "max_inclusive": 3}:
        out.append(f"the guardian count is not the jar's 1..3 uniform: {count!r}")
    if (CONTENT / "data" / "minecraft" / "tags" / "worldgen" / "biome" / "has_structure" / "monument.json").exists():
        # The pin's Monument start branch never reads the structure's biome
        # set (start.rs:1510-1531), so a has_structure tag proves nothing.
        out.append("a has_structure/monument tag patch is back; it does not work at this pin")
    if (CONTENT / "data" / "minecraft" / "worldgen").exists():
        # Measured on hosted run 50305173984: the package check refuses non-tag
        # vanilla data files ("a mod adds files in its own namespaces ... or to
        # vanilla's atlases"), even though the pin's generator would read a
        # structure_set override (overrides.rs).
        out.append("a non-tag vanilla worldgen override is shipped; the package check refuses it")
    surrounding = (
        CONTENT / "data" / "minecraft" / "tags" / "worldgen" / "biome"
        / "required_ocean_monument_surrounding.json"
    )
    if not surrounding.is_file():
        out.append(
            "the required_ocean_monument_surrounding tag override is missing: "
            "vanilla monuments are not suppressed"
        )
    else:
        doc = json.loads(surrounding.read_text())
        if doc.get("replace") is not True or doc.get("values") != []:
            out.append(
                "the required_ocean_monument_surrounding override does not empty the tag: "
                f"{doc!r}"
            )
    licence_dir = CONTENT / "data" / NS / "licence"
    for name, source in (("copying.txt", PORT / "LICENSE"), ("notice.txt", PORT / "LICENSE-NOTICE.md")):
        inside = licence_dir / name
        if not inside.is_file():
            out.append(f"data/{NS}/licence/{name} is missing: the package would carry no licence text")
        elif not filecmp.cmp(source, inside, shallow=False):
            out.append(f"data/{NS}/licence/{name} differs from the port's {source.name}")
    ctag = CONTENT / "data" / "c" / "tags" / "worldgen" / "biome" / "deep_ocean.json"
    if not ctag.is_file():
        out.append("the c:deep_ocean tag patch is missing")
    if (CONTENT / "data" / "yungsapi").exists():
        out.append("data/yungsapi must stay out of the package (YUNG's API's namespace)")
    if not filecmp.cmp(
        PATCHES / "data" / NS / "worldgen" / "processor_list" / "main.json",
        CONTENT / "data" / NS / "worldgen" / "processor_list" / "main.json",
        shallow=False,
    ):
        out.append("the carried processor list differs from the patch")
    if not filecmp.cmp(
        PATCHES / "data" / NS / "worldgen" / "structure" / "ocean_monument.json",
        CONTENT / "data" / NS / "worldgen" / "structure" / "ocean_monument.json",
        shallow=False,
    ):
        out.append("the carried structure differs from the spawn-override patch")
    return out


def main() -> int:
    if "--check" in sys.argv[1:]:
        if not (CONTENT / "data").is_dir():
            print("content/ is not assembled yet", file=sys.stderr)
            return 1
    else:
        if not (CARRY / "data").is_dir():
            print(f"missing {CARRY}: run the carry into ports/betteroceanmonuments/work first", file=sys.stderr)
            return 1
        apply()
    issues = problems()
    for issue in issues:
        print(f"FAIL: {issue}", file=sys.stderr)
    if issues:
        return 1
    print("patches applied and verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
