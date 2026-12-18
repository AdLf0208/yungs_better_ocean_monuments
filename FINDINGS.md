# YUNG's Better Ocean Monuments 4.1.2 — jar inventory (FINDINGS)

Written **before any file was copied** into the port, per the brief. Everything
here is read from the jar itself, not from the mod's page or name.

- **Jar:** `YungsBetterOceanMonuments-1.21.1-NeoForge-4.1.2.jar`
- **Size:** 1,025,571 B · **169 entries** · 3,563,895 B uncompressed
- **SHA-1:** `fba629defdb92ad99ec4f411895afb6e19555a18` (= ATM10's `modrinthHash`
  in `config/crash_assistant/modlist.json`, so this is the pack's exact build)
- **SHA-256:** `cdcf8fe0e08c75261048d43c6ed4898972d23e096dd04a2524c136f06416ab02`
- **Modrinth:** project `3dT9sgt4`, version `yFjEcj2g`, published 2024-11-21
- **Licence:** `META-INF/neoforge.mods.toml` `license = "LGPLv3"`; the jar ships
  `LICENSE_YungsBetterOceanMonuments` = the **GNU LGPL v3** text (165 lines,
  7,817 B). Rank 1 (copyleft); see `notes.md`.
- **Pack format:** `48` (1.21.1). Depends on `yungsapi >= 1.21.1-NeoForge-5.1.3`
  (required) and `neoforge [21.0.0,)`.

## What the jar is made of

| Kind | Count | Notes |
|---|---:|---|
| `data/betteroceanmonuments/structure/**/*.nbt` | **59** | structure templates |
| `worldgen/structure` | 1 | `ocean_monument` — type `yungsapi:yung_jigsaw` |
| `worldgen/structure_set` | 1 | `ocean_monument` — `minecraft:random_spread` |
| `worldgen/template_pool` | 13 | 67 elements: 42 `minecraft:single_pool_element` + 25 `yungsapi:yung_single_element` |
| `worldgen/processor_list` | 1 | `main` — **10 Java processor types** |
| `loot_table` | 1 | `chests/upper_side_chamber` |
| `tags/worldgen/biome` | 1 | `has_structure/better_ocean_monument` |
| `tags/worldgen/structure` | 1 | its own `better_ocean_monuments` |
| `data/minecraft/tags/worldgen/structure` | 1 | `on_ocean_explorer_maps` |
| `data/yungsapi/...` | 1 | `remove_magma_feature_in` (YUNG's API's namespace) |
| `assets/**/lang` | 3 | `en_us`, `ru_ru`, `uk_ua` (config/command keys only) |
| icons | 3 | `icon.png`, `catalogue_icon.png`, `catalogue_background.png` |
| **Java classes** | **28** | 10 structure processors, 4 mixins, config/module/services |
| mixin configs | 1 | `betteroceanmonuments.mixins.json` |

No blocks, no items, no recipes, no textures: **the whole mod is worldgen data
plus the Java processors that interpret it.** That is the `data` tier shape, and
it is why the port is a content `.hmod` with no native module.

## The structure (the thing the port must place)

`worldgen/structure/ocean_monument.json`:

```json
{ "type": "yungsapi:yung_jigsaw",
  "biomes": "#betteroceanmonuments:has_structure/better_ocean_monument",
  "step": "surface_structures", "start_pool": "betteroceanmonuments:starts",
  "start_jigsaw_name": "betteroceanmonuments:anchor", "size": 20,
  "start_height": {"type": "minecraft:uniform",
                   "min_inclusive": {"absolute": 54}, "max_inclusive": {"absolute": 64}},
  "max_distance_from_center": 80, "use_expansion_hack": false,
  "spawn_overrides": {"monster": {"bounding_box": "piece",
    "spawns": [{"type": "minecraft:guardian", "weight": 1, "minCount": 1, "maxCount": 3}]}} }
```

- `structure_set/ocean_monument.json`: `random_spread`, spacing **50**,
  separation **20**, salt `784827271`.
- Biome tag: `#minecraft:is_deep_ocean` + the optional `#c:deep_ocean`.
- The start pool is one element, `betteroceanmonuments:start`, projection
  `rigid`, processors `betteroceanmonuments:main`.
- `start.nbt` is **115 × 64 × 126**, the largest template in the jar (and one of
  the seven ATM10 templates past the old 1,000,000-tag cap, `docs/modpacks.md`
  §"Big templates"); it holds **556 `minecraft:jigsaw` blocks** (551 with a
  `target` name) and **2 chests**, one carrying
  `LootTable = betteroceanmonuments:chests/upper_side_chamber`.

Every template's palette resolves to 45 vanilla blocks — prismarine family,
sea lantern, kelp/kelp_plant/tall_seagrass, bubble_column, wet_sponge,
oxidized copper family, dripstone, gold/raw gold block, glass panes, stained
glass, TNT, target, soul sand, magma_block, brick/red sandstone/end stone brick
slabs, jigsaw, chest, air, water. **No mod block ids at all**, so nothing in the
templates needs a registration.

## The ten processors (the mod's only code, carried as Horizon processor types)

`worldgen/processor_list/main.json` names, in order:

1. `random_prismarine_slab_decoration_processor`
2. `random_dark_prismarine_slab_decoration_processor`
3. `sand_gravel_processor`
4. `random_oxidization_processor`
5. `structure_void_processor`
6. `air_processor`
7. `waterlog_processor`
8. `seagrass_processor`
9. `random_sponge_processor`
10. `leg_processor`

`docs/modpacks.md` §4 already documents what each one means at this pin: the
slab/sand-gravel/oxidization/sponge ones are `horizon:pick` draws on the mod's
own `nextFloat` order, the placeholders are vanilla `rule` swaps,
`structure_void_processor` is `horizon:keep_world_block`, `air_processor`
floods air below sea level (`horizon:flood_air`), `waterlog_processor` is
`horizon:waterlog` (and marks edge water for postprocessing), and
`leg_processor` is `horizon:yung_pillar`. This is exactly **why the port is a
carry, not a rewrite**: the processors are the mod's behaviour and the carry
translates them into the game's own data-driven replacements.

## Mixins and disabled vanilla content

`betteroceanmonuments.mixins.json` has four mixins: `DisableVanillaMonumentsMixin`
(the mod turns vanilla ocean monuments off), `LocateVanillaMonumentCommandMixin`
(its own `/locate` message), `PersistentTridentMixin` (tridents in monument
water) and `ProjectileAccessor`. A content port can express the first as
`horizon:disables` on the structure (the game supports it; `docs/modpacks.md`
§"YUNG's API"), and cannot express the trident/command ones — they are recorded
as gaps in `notes.md`, not faked.

## Things this jar does NOT contain

- **No `neoforge/biome_modifier`**, no features, no carvers.
- **No spawn eggs/items**; the `spawn_overrides` guardian spawn is structure data.
- **No config defaults shipped as JSON**: the Java config module writes them at
  runtime (`disableVanillaMonuments` default true). The carry cannot read Java,
  so the port adopts the documented default when it decides to disable vanilla
  monuments, and records the source of that claim in `notes.md`.

## What the carry must produce (checklist for `verify_content.py`)

`worldgen/structure` 1 · `worldgen/structure_set` 1 · `worldgen/template_pool`
13 (67 elements, 0 left at `yungsapi:` types) · `worldgen/processor_list` 1 with
10 `horizon:`/`minecraft:` processors (0 `betteroceanmonuments:` processor
types) · `structure/**` 59 NBT byte-identical apart from the documented
`minecraft:chain → minecraft:iron_chain` rename (checked: **no** chain in this
jar's palettes) · `loot_table` 1 in 26.3 shape · biome tag 1 · structure tags 2 ·
lang 3.
