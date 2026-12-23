# The port's hand patches — where each comes from

`tools/apply_patches.py` copies these over a fresh carry (the carry deletes
`content/data` each run, so nothing hand-edited may live there).

## `data/betteroceanmonuments/worldgen/processor_list/main.json`

The jar's `worldgen/processor_list/main.json` names ten Java processor types.
The carry at this pin drops **all ten** (`carry-report.json` →
`worldgen_types.processors_dropped`, and the carried list is `{"processors": []}`),
which leaves a monument that places dry and undecorated.

The replacement list keeps the jar's order and re-expresses each processor as
the game's own data-driven type. The behaviour was read from the mod's public
repository, commit `1139c31` (**v4.1.2**, the pack's build):

```text
Common/src/main/java/com/yungnickyoung/minecraft/betteroceanmonuments/world/processor/
  AirProcessor.java                            → horizon:flood_air
  WaterlogProcessor.java                       → horizon:waterlog
  StructureVoidProcessor.java                  → horizon:keep_world_block
  LegProcessor.java                            → horizon:yung_pillar
  RandomPrismarineSlabDecorationProcessor.java → horizon:pick (redraw)
  RandomDarkPrismarineSlabDecorationProcessor.java → horizon:pick (redraw)
  RandomOxidizationProcessor.java              → 4 × horizon:pick (redraw, keep_properties on stairs/slab)
  RandomSpongeProcessor.java                   → horizon:pick
  SandGravelProcessor.java                     → minecraft:rule
  SeagrassProcessor.java                       → minecraft:rule (3 rules)
```

`git diff 1139c31 HEAD -- …/world/processor/` is 45 lines of API renames
(`getMinBuildHeight()`→`getMinY()`, annotation removals), so the v5 processor
behaviour is the 4.1.2 behaviour. **No Java was copied or translated**: the
numbers and block ids were read, and the equivalents are the game's processor
types (`horizon-world/src/worldgen/structure/processor/{sea_level,pillars}.rs`
document each one against the same mod).

## `data/c/tags/worldgen/biome/deep_ocean.json`

The jar's biome tag names `{"id": "#c:deep_ocean", "required": false}`. 26.3
ships no `data/c/tags`, so the entry is skipped; the mod's structures still start
from `#minecraft:is_deep_ocean`. This file restores the convention tag with its
four vanilla deep-ocean biomes (NeoForge 1.21.1's generated values), so a pack
that renames oceans still matches the mod's intent.

## `outside/yungsapi/tags/worldgen/structure/remove_magma_feature_in.json`

Kept out of the package. `yungsapi` is YUNG's API's namespace (a library, no
Horizon API at this pin); the file is inert without that mod's code, and two
packs may not own one namespace. Recorded as a gap in `notes.md`.

## Tried and rejected

`data/minecraft/tags/worldgen/biome/has_structure/monument.json` with
`{"replace": true, "values": []}` — the closest data form of the mod's
`DisableVanillaMonumentsMixin`. Measured as a no-op at this pin: the loader logs
the replacement and the vanilla monument still generates (122 sea lanterns /
6,848 prismarine at the located site, the same as without the content). Removed;
see `notes.md` → gaps and
`ports/_shared/evidence/betteroceanmonuments/probe-vanilla-monument-tag.log`.
