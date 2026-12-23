#!/usr/bin/env python3
"""Static fidelity check: the carried worldgen against the ATM10 1.21.1 jar.

Every count is read from the jar and compared with what the port will load; the
worldgen is checked structurally (the processor mapping this port applies by
hand, the YUNG's API types the game reads as they ship), and every id a
structure, pool, processor list, loot table or template names is resolved against
the packed 26.3 tables (blocks, items, biomes, tags) so an id that would
silently become air or an empty tag fails here instead of in game.

Usage: verify_content.py [--content DIR] [--jar FILE] [--resources DIR]
"""

from __future__ import annotations

import argparse
import collections
import json
import sys
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nbt  # noqa: E402

PORT = Path(__file__).resolve().parent.parent
DEFAULT_JAR = PORT.parent / "_shared/licence-cache/betteroceanmonuments-4.1.2.jar"
DEFAULT_CONTENT = PORT / "content"
DEFAULT_RES = Path("/home/adlf/Desktop/horizon/.local/horizon-client/26.3")
NS = "betteroceanmonuments"

# The ten Java processors of the jar, in the jar's order, as the game's types.
EXPECTED_PROCESSORS = [
    "horizon:pick",  # random prismarine slab decoration
    "horizon:pick",  # random dark prismarine slab decoration
    "minecraft:rule",  # sand/gravel
    "horizon:pick",  # random oxidization: oxidized copper
    "horizon:pick",  # random oxidization: cut copper
    "horizon:pick",  # random oxidization: cut copper stairs
    "horizon:pick",  # random oxidization: cut copper slab
    "horizon:keep_world_block",  # structure void
    "horizon:flood_air",  # air
    "horizon:waterlog",  # waterlog
    "minecraft:rule",  # seagrass
    "horizon:pick",  # random sponge
    "horizon:yung_pillar",  # leg
]


class Verifier:
    def __init__(self, jar: Path, content: Path, res: Path) -> None:
        self.jar = zipfile.ZipFile(jar)
        self.jar_names = set(self.jar.namelist())
        self.content = content
        self.res = res
        self.failures: list[str] = []
        self.blocks = {state[0] for state in json.loads((res / "facts.json").read_text())["states"]}
        self.items = set(json.loads((res / "items.json").read_text()))
        self.biomes = set(json.loads((res / "worldgen/biomes.json").read_text()))
        self.biome_tag_ids = set(json.loads((res / "worldgen/biome_tags.json").read_text()))

    # ---------------------------------------------------------------- helpers
    def ok(self, message: str) -> None:
        print(f"ok: {message}")

    def fail(self, message: str) -> None:
        self.failures.append(message)
        print(f"FAIL: {message}", file=sys.stderr)

    def jar_json(self, name: str) -> dict:
        return json.loads(self.jar.read(name).decode("utf-8"))

    def content_json(self, rel: str) -> dict:
        return json.loads((self.content / rel).read_text())

    def jar_files(self, prefix: str, suffix: str) -> list[str]:
        return sorted(
            n[len(prefix) :] for n in self.jar_names if n.startswith(prefix) and n.endswith(suffix)
        )

    def content_files(self, prefix: str, suffix: str) -> list[str]:
        root = self.content / prefix
        if not root.is_dir():
            return []
        return sorted(str(p.relative_to(root)) for p in root.rglob(f"*{suffix}"))

    def pool_ids(self) -> set[str]:
        return {
            f"{NS}:{rel[: -len('.json')]}"
            for rel in self.content_files(f"data/{NS}/worldgen/template_pool", ".json")
        }

    def template_ids(self) -> set[str]:
        return {
            f"{NS}:{rel[: -len('.nbt')]}"
            for rel in self.content_files(f"data/{NS}/structure", ".nbt")
        }

    def tag_resolves(self, tag: str) -> bool:
        """A biome tag id is packed, delivered by the port, or another content tag."""
        ns, _, path = tag.partition(":")
        if tag in self.biome_tag_ids:
            return True
        return (self.content / f"data/{ns}/tags/worldgen/biome/{path}.json").is_file()

    def template_path(self, ident: str) -> Path:
        ns, _, path = ident.partition(":")
        return self.content / f"data/{ns}/structure/{path}.nbt"

    def block_ok(self, ident: str) -> bool:
        return ident == "minecraft:air" or ident in self.blocks

    def state_ok(self, value) -> bool:
        if isinstance(value, str):
            return self.block_ok(value.split("[", 1)[0])
        if isinstance(value, dict):
            ident = value.get("id") or value.get("Name")
            return isinstance(ident, str) and self.block_ok(ident)
        return False

    # ------------------------------------------------------------------ counts
    def counts(self) -> None:
        expected = {
            "worldgen/structure": len(self.jar_files(f"data/{NS}/worldgen/structure/", ".json")),
            "worldgen/structure_set": len(self.jar_files(f"data/{NS}/worldgen/structure_set/", ".json")),
            "worldgen/template_pool": len(self.jar_files(f"data/{NS}/worldgen/template_pool/", ".json")),
            "worldgen/processor_list": len(self.jar_files(f"data/{NS}/worldgen/processor_list/", ".json")),
            "structure": len(self.jar_files(f"data/{NS}/structure/", ".nbt")),
            "loot_table": len(self.jar_files(f"data/{NS}/loot_table/", ".json")),
            "tags/worldgen/biome": len(self.jar_files(f"data/{NS}/tags/worldgen/biome/", ".json")),
        }
        names = {
            "worldgen/structure": "structures",
            "worldgen/structure_set": "structure sets",
            "worldgen/template_pool": "template pools",
            "worldgen/processor_list": "processor lists",
            "structure": "structure templates (NBT)",
            "loot_table": "loot tables",
            "tags/worldgen/biome": "biome tags",
        }
        for rel, want in expected.items():
            got = len(
                self.content_files(f"data/{NS}/{rel}", ".nbt" if rel == "structure" else ".json")
            )
            if got == want:
                self.ok(f"jar: {want} {names[rel]}; content: {got}")
            else:
                self.fail(f"{names[rel]}: jar has {want}, content has {got}")
        if expected["worldgen/structure"] != 1 or expected["structure"] != 59:
            self.fail(
                f"unexpected jar shape: {expected['worldgen/structure']} structures, "
                f"{expected['structure']} templates (expected 1 and 59)"
            )
        c_tag = self.content / "data/c/tags/worldgen/biome/deep_ocean.json"
        if c_tag.is_file():
            self.ok("convention biome tag c:deep_ocean delivered")
        else:
            self.fail("data/c/tags/worldgen/biome/deep_ocean.json is missing")
        lang = sorted((self.content / f"assets/{NS}/lang").glob("*.json"))
        if len(lang) == 3:
            self.ok("lang: the jar's 3 files (en_us, ru_ru, uk_ua)")
        else:
            self.fail(f"lang: expected 3 files, found {len(lang)}")

    # ------------------------------------------------------------ the structure
    def structures(self) -> None:
        structure = self.content_json(f"data/{NS}/worldgen/structure/ocean_monument.json")
        jar = self.jar_json(f"data/{NS}/worldgen/structure/ocean_monument.json")
        pools = self.pool_ids()
        if structure.get("type") == "yungsapi:yung_jigsaw":
            self.ok("structure: type yungsapi:yung_jigsaw (the game reads it as it ships)")
        else:
            self.fail(f"structure type is {structure.get('type')!r}, expected yungsapi:yung_jigsaw")
        if structure.get("start_pool") in pools:
            self.ok(f"structure: start_pool {structure['start_pool']} is a carried pool")
        else:
            self.fail(f"structure start_pool {structure.get('start_pool')} is not a carried pool")
        biomes = structure.get("biomes", "")
        tag = biomes[1:] if biomes.startswith("#") else ""
        if tag and self.tag_resolves(tag):
            self.ok(f"structure: biome tag {biomes} resolves in 26.3")
        else:
            self.fail(f"structure biome tag {biomes} resolves to nothing in 26.3")
        for key in ("start_height", "size", "max_distance_from_center", "start_jigsaw_name",
                    "use_expansion_hack", "step"):
            if structure.get(key) != jar.get(key):
                self.fail(f"structure field {key} differs from the jar: {structure.get(key)!r} != {jar.get(key)!r}")
        if structure.get("start_height") == jar.get("start_height"):
            self.ok("structure: start_height, size, max_distance_from_center and anchor are the jar's")
        # 26.3 reads a spawn override's group size from `count` (a number,
        # `minecraft:constant` or `min_inclusive`/`max_inclusive`). The jar's
        # 1.21.1 `minCount`/`maxCount` is silently ignored by parse_entries at
        # the pin, so the raw carry would spawn one guardian at a time instead
        # of the mod's 1..3. Verify the port carries the 26.3 shape with the
        # jar's type, weight and bounds preserved.
        overrides = structure.get("spawn_overrides") or {}
        jar_overrides = jar.get("spawn_overrides") or {}
        if set(overrides) != set(jar_overrides):
            self.fail(f"spawn override categories differ from the jar: {sorted(overrides)} != {sorted(jar_overrides)}")
            return
        for category, override in overrides.items():
            jar_override = jar_overrides[category]
            if override.get("bounding_box") != jar_override.get("bounding_box"):
                self.fail(f"{category}: bounding_box differs from the jar: {override.get('bounding_box')!r}")
            spawns = override.get("spawns") or []
            jar_spawns = jar_override.get("spawns") or []
            if len(spawns) != len(jar_spawns):
                self.fail(f"{category}: {len(spawns)} spawns, the jar has {len(jar_spawns)}")
                continue
            for spawn, jar_spawn in zip(spawns, jar_spawns):
                if (spawn.get("type"), spawn.get("weight")) != (jar_spawn.get("type"), jar_spawn.get("weight")):
                    self.fail(f"{category}: spawn type/weight differs from the jar: {spawn!r} != {jar_spawn!r}")
                count = spawn.get("count")
                if isinstance(count, dict):
                    lo = count.get("min_inclusive", count.get("value"))
                    hi = count.get("max_inclusive", count.get("value"))
                elif isinstance(count, int):
                    lo = hi = count
                else:
                    lo = hi = None
                if (lo, hi) != (jar_spawn.get("minCount"), jar_spawn.get("maxCount")):
                    self.fail(
                        f"{category}: spawn uses 1.21.1 minCount/maxCount that 26.3 ignores "
                        f"(count={count!r}); expected the jar's "
                        f"{jar_spawn.get('minCount')}..{jar_spawn.get('maxCount')} in 26.3's `count`"
                    )
                else:
                    self.ok(
                        f"structure: {category} override carries {spawn['type']} weight "
                        f"{spawn['weight']} with the jar's {lo}..{hi} count in 26.3's `count` shape"
                    )
        start = structure.get("start_jigsaw_name")
        if start:
            names = self._jigsaw_names(self.template_path(structure["start_pool"].replace("starts", "start")))
            if start in names:
                self.ok(f"structure: start_jigsaw_name {start} exists in the start template")
            else:
                self.fail(f"start template has no jigsaw named {start}")

    def _jigsaw_names(self, path: Path) -> set[str]:
        if not path.is_file():
            return set()
        root = nbt.read(str(path))
        out = set()
        for block in root.get("blocks", []):
            tag = block.get("nbt")
            if isinstance(tag, dict) and tag.get("id") == "minecraft:jigsaw" and tag.get("name"):
                out.add(tag["name"])
        return out

    def structure_sets(self) -> None:
        sets = self.content_files(f"data/{NS}/worldgen/structure_set", ".json")
        if len(sets) != 1:
            self.fail(f"expected 1 structure set, found {len(sets)}")
            return
        doc = self.content_json(f"data/{NS}/worldgen/structure_set/{sets[0]}")
        jar = self.jar_json(f"data/{NS}/worldgen/structure_set/{sets[0]}")
        if doc.get("placement") == jar.get("placement"):
            self.ok("structure set: placement is the jar's (random_spread, 50/20, salt 784827271)")
        else:
            self.fail(f"structure set placement differs: {doc.get('placement')}")
        known = {f"{NS}:ocean_monument"}
        named = {e["structure"] for e in doc.get("structures", [])}
        if named == known:
            self.ok("structure set: its one entry is the carried structure")
        else:
            self.fail(f"structure set names unknown structures: {sorted(named - known)}")

    # ---------------------------------------------------------------- pools
    def template_pools(self) -> None:
        pools = self.pool_ids()
        elements = 0
        kinds = collections.Counter()
        missing: list[str] = []
        missing_pool: list[str] = []
        unknown_processors: list[str] = []
        for rel in self.content_files(f"data/{NS}/worldgen/template_pool", ".json"):
            doc = self.content_json(f"data/{NS}/worldgen/template_pool/{rel}")
            fallback = doc.get("fallback", "minecraft:empty")
            if fallback != "minecraft:empty" and fallback not in pools:
                missing_pool.append(fallback)
            for entry in doc.get("elements", []):
                element = entry.get("element", {})
                elements += 1
                kinds[element.get("element_type", "")] += 1
                location = element.get("location")
                if location and not self.template_path(location).is_file():
                    missing.append(location)
                processors = element.get("processors")
                if processors not in (None, f"{NS}:main"):
                    unknown_processors.append(f"{rel}: {processors}")
        allowed = {"minecraft:single_pool_element", "yungsapi:yung_single_element"}
        if set(kinds) <= allowed:
            self.ok(f"template pools: {elements} elements, types {dict(kinds)} (the game reads both)")
        else:
            self.fail(f"unexpected pool element types: {dict(kinds)}")
        if missing:
            self.fail(f"{len(missing)} pool elements name a missing NBT, e.g. {missing[:3]}")
        else:
            self.ok("template pools: every element location has its carried NBT")
        if missing_pool:
            self.fail(f"pools fall back to unknown pools: {sorted(set(missing_pool))[:3]}")
        else:
            self.ok("template pools: every fallback pool exists or is minecraft:empty")
        if unknown_processors:
            self.fail(f"pool elements name other processor lists: {unknown_processors[:3]}")
        else:
            self.ok("template pools: every element uses the carried processor list")

    def processor_lists(self) -> None:
        rels = self.content_files(f"data/{NS}/worldgen/processor_list", ".json")
        if rels != ["main.json"]:
            self.fail(f"expected one processor list, found {rels}")
            return
        doc = self.content_json(f"data/{NS}/worldgen/processor_list/main.json")
        kinds = [p.get("processor_type", "") for p in doc.get("processors", [])]
        if kinds == EXPECTED_PROCESSORS:
            self.ok(f"processor list: the jar's 10 Java processors carried as {len(kinds)} game types, in order")
        else:
            self.fail(f"processor list differs from the mapping:\n  got  {kinds}\n  want {EXPECTED_PROCESSORS}")
        for processor in doc.get("processors", []):
            for key in ("block", "default"):
                value = processor.get(key)
                if isinstance(value, dict):
                    self.state_ok(value.get("state")) or self.fail(f"{key} state is unknown: {value}")
                elif isinstance(value, str):
                    self.block_ok(value) or self.fail(f"{key} block is unknown: {value}")
            for pick in processor.get("picks", []):
                if not self.state_ok(pick.get("state")):
                    self.fail(f"pick state is unknown: {pick.get('state')}")
            for rule in processor.get("rules", []):
                if not self.state_ok(rule.get("output_state")):
                    self.fail(f"rule output is unknown: {rule.get('output_state')}")
                pred = rule.get("input_predicate", {})
                if not self.block_ok(pred.get("block", "")):
                    self.fail(f"rule input block is unknown: {pred.get('block')}")
            for block in processor.get("blocks", []):
                if not self.block_ok(block):
                    self.fail(f"processor block is unknown: {block}")
            for key in ("target_block",):
                value = processor.get(key)
                if value is not None and not self.state_ok(value):
                    self.fail(f"{key} is unknown: {value}")
        if any(k.startswith(f"{NS}:") for k in kinds):
            self.fail("a Java processor type is still in the list")

    # -------------------------------------------------------------- templates
    def templates(self) -> None:
        unknown_blocks = collections.Counter()
        unknown_loot = []
        files = 0
        jigsaws = 0
        for path in sorted((self.content / f"data/{NS}/structure").rglob("*.nbt")):
            files += 1
            root = nbt.read(str(path))
            for entry in root.get("palette", []):
                name = entry.get("Name") or entry.get("id")
                if isinstance(name, str) and not self.block_ok(name):
                    unknown_blocks[name] += 1
            for block in root.get("blocks", []):
                tag = block.get("nbt")
                if not isinstance(tag, dict):
                    continue
                if tag.get("id") == "minecraft:jigsaw":
                    jigsaws += 1
                loot_table = tag.get("LootTable")
                if isinstance(loot_table, str) and not loot_table.startswith("minecraft:"):
                    ns, _, rest = loot_table.partition(":")
                    if not (self.content / f"data/{ns}/loot_table/{rest}.json").is_file():
                        unknown_loot.append(loot_table)
        if unknown_blocks:
            self.fail(f"templates name blocks 26.3 does not have: {dict(unknown_blocks)}")
        else:
            self.ok(f"templates: {files} NBT palettes use only blocks 26.3 has")
        if unknown_loot:
            self.fail(f"templates name loot tables the port does not carry: {sorted(set(unknown_loot))}")
        else:
            self.ok("templates: every container's LootTable is a carried table")
        if jigsaws >= 556:
            self.ok(f"templates: {jigsaws} jigsaw blocks carried (the start template's 556 included)")
        else:
            self.fail(f"only {jigsaws} jigsaw blocks found, expected at least the start template's 556")

    def loot(self) -> None:
        unknown = collections.Counter()
        tables = 0
        for rel in self.content_files(f"data/{NS}/loot_table", ".json"):
            tables += 1
            doc = self.content_json(f"data/{NS}/loot_table/{rel}")

            def scan(value) -> None:
                if isinstance(value, dict):
                    if value.get("type") == "minecraft:item" and isinstance(value.get("name"), str):
                        if value["name"] not in self.items:
                            unknown[value["name"]] += 1
                    for child in value.values():
                        scan(child)
                elif isinstance(value, list):
                    for child in value:
                        scan(child)

            scan(doc)
        if unknown:
            self.fail(f"loot names items 26.3 does not have: {dict(unknown)}")
        else:
            self.ok(f"loot tables: {tables} upgraded to 26.3, every item exists")

    def biome_tags(self) -> None:
        doc = self.content_json(f"data/{NS}/tags/worldgen/biome/has_structure/better_ocean_monument.json")
        jar = self.jar_json(f"data/{NS}/tags/worldgen/biome/has_structure/better_ocean_monument.json")
        if doc.get("values") != jar.get("values"):
            self.fail(f"the mod's biome tag changed: {doc.get('values')}")
            return
        missing = []
        for value in doc["values"]:
            if isinstance(value, dict):
                if value.get("required") is False:
                    continue
                value = value.get("id")
            if not isinstance(value, str):
                continue
            if value.startswith("#"):
                if not self.tag_resolves(value[1:]):
                    missing.append(value)
            elif value not in self.biomes:
                missing.append(value)
        if missing:
            self.fail(f"biome tag entries resolve to nothing: {missing}")
        else:
            self.ok("biome tag: #minecraft:is_deep_ocean resolves, #c:deep_ocean is delivered")
        for value in self.content_json("data/c/tags/worldgen/biome/deep_ocean.json")["values"]:
            if value not in self.biomes:
                self.fail(f"c:deep_ocean names a biome 26.3 does not have: {value}")

    def vanilla_monument(self) -> None:
        """The mod's default: vanilla ocean monuments are disabled.

        The package check admits only tags in the vanilla namespace, so the
        route is `#minecraft:required_ocean_monument_surrounding`: the pin's
        Monument start branch requires every quart cell in a 29-block radius
        to be in that tag (start.rs:440-441 reads it, start.rs:1510-1531
        tests it), so an empty tag makes no vanilla monument start and
        `/locate` cannot find one. Two other routes were measured and are
        guarded here: a `has_structure` biome tag is never read by the branch,
        and a `worldgen/structure_set` override is refused by the package
        check (hosted run 50305173984: "a mod adds files in its own
        namespaces ... or to vanilla's atlases").
        """
        for tag in ("monument", "ocean_monument"):
            rel = f"data/minecraft/tags/worldgen/biome/has_structure/{tag}.json"
            if (self.content / rel).exists():
                self.fail(
                    f"{rel} is shipped; the pin's Monument start branch ignores the "
                    "structure's biome set (start.rs:1510-1531), so it proves nothing"
                )
        if (self.content / "data/minecraft/worldgen").exists():
            self.fail(
                "a non-tag vanilla worldgen override is shipped; the package check "
                "refuses it (measured on hosted run 50305173984)"
            )
        vanilla_tag = (
            self.res / "data/minecraft/tags/worldgen/biome/required_ocean_monument_surrounding.json"
        )
        values = json.loads(vanilla_tag.read_text()).get("values") or []
        if not values:
            self.fail(
                "the prepared 26.3 required_ocean_monument_surrounding tag is already "
                "empty; the suppression assertion would be vacuous"
            )
            return
        rel = "data/minecraft/tags/worldgen/biome/required_ocean_monument_surrounding.json"
        if not (self.content / rel).is_file():
            self.fail(f"{rel} is missing: the vanilla monument is not suppressed (the mod's default)")
            return
        doc = json.loads((self.content / rel).read_text())
        if doc.get("replace") is not True:
            self.fail(f"the surrounding-tag override does not replace the tag: {doc!r}")
        elif doc.get("values") != []:
            self.fail(f"the surrounding-tag override still lists values: {doc.get('values')!r}")
        else:
            self.ok(
                "vanilla monument: required_ocean_monument_surrounding is emptied "
                "(the mod's disableVanillaMonuments default)"
            )

    def leftovers(self) -> None:
        if (self.content / "data/yungsapi").exists():
            self.fail("data/yungsapi must stay out of the package (YUNG's API's namespace)")
        else:
            self.ok("outside: the yungsapi tag is not shipped (kept in patches/outside)")
        for path in list((self.content / f"data/{NS}/worldgen").rglob("*.json")):
            text = path.read_text()
            for bad in (f"{NS}:air_processor", f"{NS}:leg_processor", "yungsapi:yung_single_element"):
                if bad in text and bad != "yungsapi:yung_single_element":
                    self.fail(f"{path.relative_to(self.content)} still names {bad}")
        self.ok("worldgen JSON: no betteroceanmonuments: processor type left anywhere")

    # --------------------------------------------------------------------- run
    def run(self) -> int:
        self.counts()
        self.structures()
        self.structure_sets()
        self.template_pools()
        self.processor_lists()
        self.templates()
        self.loot()
        self.biome_tags()
        self.vanilla_monument()
        self.leftovers()
        if self.failures:
            print(f"FAIL: {len(self.failures)} checks failed")
            return 1
        print("PASS: carried content matches the jar and every id resolves in 26.3")
        return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    parser.add_argument("--content", type=Path, default=DEFAULT_CONTENT)
    parser.add_argument("--resources", type=Path, default=DEFAULT_RES)
    args = parser.parse_args()
    for path, what in ((args.jar, "jar"), (args.content, "content"), (args.resources, "prepared resources")):
        if not path.exists():
            print(f"missing {what}: {path}", file=sys.stderr)
            return 2
    return Verifier(args.jar, args.content, args.resources).run()


if __name__ == "__main__":
    raise SystemExit(main())
