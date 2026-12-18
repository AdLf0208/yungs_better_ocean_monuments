# betteroceanmonuments — YUNG's Better Ocean Monuments (port notes)

Ported from **YUNG's Better Ocean Monuments `1.21.1-NeoForge-4.1.2`** for
Minecraft Java **26.3** on Horizon **`1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9`**
(horizon-mixins `5a64af938ec86b00d53d16a408aabc0038fb3e57`). **Content-only
`.hmod`**: no native module, no Rust, no hooks, no mixins.

**Class + tier:** `content` / `data` (`ports/_shared/source-map/atm10-sources.csv:67`,
`ports/ledger.csv:67`, mirroring `docs/modpacks/atm10-mods.csv`).
**Approach** from `horizon/docs/modpacks.md` §"Carry-over: data and assets": the
tier's carry-over shape — the jar's `assets/` and `data/` in 26.3 form, with the
mod's Java structure processors carried as the game's own processor types
(§"Worldgen carry-over"; the game's `processor/sea_level.rs` says so of
`horizon:flood_air` in its own header). Nothing is re-tiered: the mod's whole
content is worldgen, so the package is the worldgen.

## Licence — read from the jar (LGPL-3.0-only, rank 1 copyleft)

| Evidence | Value |
|---|---|
| `META-INF/neoforge.mods.toml` | `license="LGPLv3"` |
| `LICENSE_YungsBetterOceanMonuments` in the jar | the **GNU Lesser General Public License v3** text, 165 lines, 7,817 B — shipped verbatim as this port's `LICENSE` |
| authors (same file) | `YUNGNICKYOUNG, Tera` |
| upstream | `https://github.com/YUNG-GANG/YUNGs-Better-Ocean-Monuments` |

**Rank 1 (copyleft), publishable under the same licence with the complete
corresponding source** (this directory). Still **local-only until the campaign
maintainer approves publishing** (ARCHITECTURE.md §8). `LICENSE-NOTICE.md` in the
port and inside the `.hmod` records all of the above.

## Provenance

| Field | Value |
|---|---|
| jar | `YungsBetterOceanMonuments-1.21.1-NeoForge-4.1.2.jar`, 1,025,571 B, 169 entries |
| SHA-1 | `fba629defdb92ad99ec4f411895afb6e19555a18` — **equal to ATM10's `modrinthHash`** in `config/crash_assistant/modlist.json`, so this is the pack's exact build |
| SHA-256 | `cdcf8fe0e08c75261048d43c6ed4898972d23e096dd04a2524c136f06416ab02` |
| Modrinth | project `3dT9sgt4`, version `yFjEcj2g`, published 2024-11-21 |
| kept as evidence | `ports/_shared/licence-cache/betteroceanmonuments-4.1.2.jar` |
| required dependency | `yungsapi >= 1.21.1-NeoForge-5.1.3` (library; see gaps) |

## Inventory (from `unzip -l`, before any file was copied — `FINDINGS.md`)

| Kind | Count |
|---|---:|
| `data/betteroceanmonuments/structure/**/*.nbt` | 59 (the start template is 115×64×126, 556 jigsaw blocks, 2 chests) |
| `worldgen/structure` | 1 (`ocean_monument`, `yungsapi:yung_jigsaw`) |
| `worldgen/structure_set` | 1 (`random_spread`, spacing 50, separation 20, salt 784827271) |
| `worldgen/template_pool` | 13 (67 elements: 42 `minecraft:single_pool_element`, 25 `yungsapi:yung_single_element`) |
| `worldgen/processor_list` | 1 (`main`, **10 Java processor types**) |
| `loot_table` | 1 (`chests/upper_side_chamber`) |
| `tags/worldgen/biome` | 1 (`has_structure/better_ocean_monument` = `#minecraft:is_deep_ocean` + optional `#c:deep_ocean`) |
| tags/worldgen/structure | 1 own, 1 vanilla addition (`on_ocean_explorer_maps`), 1 `data/yungsapi/…` |
| `assets/**/lang` | 3 (`en_us`, `ru_ru`, `uk_ua`; config keys, inert) |
| Java classes / mixin configs | 28 / 1 |

No blocks, items, recipes, textures or features: the whole mod is worldgen data
plus the processors that interpret it.

## The carry (toolchain: `horizon-port-pack` from the pin)

Built in a build slot with `CARGO_INCREMENTAL=0`:
`cargo fetch --locked && cargo build --locked -p horizon-port-pack -p cargo-horizon-mod`
into `ports/betteroceanmonuments/target/carry-tool` (the pin's checkout is
shallow and its lock gained 29 registry packages, so the first fetch is online).

| Step | Result | Evidence |
|---|---|---|
| `horizon-port-pack check <jar> content` | `betteroceanmonuments: Partly. 1 loot table, 75 worldgen files port; not 10 structure processors written in Java, …` (`code.classes: 28`) | `_shared/evidence/betteroceanmonuments/check-cli.txt` |
| `horizon-port-pack carry work --resources …/26.3 betteroceanmonuments` | **83 files**, 1 loot table upgraded, **75 worldgen files** (16 JSON + 59 NBT), 0 blocks/items/recipes, 0 outside, 0 convention tags | `carry-cli.txt`, `carry-report.json` |

The carry's `worldgen_types.processors_dropped` lists **all ten** of the mod's
processor types and `processors_carried` is empty — i.e. the raw carry leaves
`{"processors": []}`, so the monument places dry and undecorated. That is the one
thing this slice had to finish by hand (below).

## Rewrites in the carried JSON (every difference from the jar, measured)

Only **4** of the jar's JSON files differ from the jar; everything else
(`structure`, `structure_set`, all 13 pools, all 3 biome/structure tags) is the
jar's content unchanged.

| File | Change | Why |
|---|---|---|
| `loot_table/chests/upper_side_chamber.json` | 2 × `functions` → `modifier` | 26.3 loot shape (the 1.21.1 key is ignored) |
| `tags/worldgen/biome/has_structure/better_ocean_monument.json` | `"replace": false` dropped | omitted means false; same tag |
| `tags/worldgen/structure/better_ocean_monuments.json` | `"replace": false` dropped | same |
| `worldgen/processor_list/main.json` | the 10 Java processors → 13 game processors | the port's one hand patch, below |

The 59 `.nbt` templates are **byte-identical** to the jar (no block id needed a
26.3 rename: the palettes hold 45 vanilla blocks, none renamed — checked, e.g. no
`minecraft:chain`).

## The hand patch: the ten processors (`patches/data/betteroceanmonuments/worldgen/processor_list/main.json`)

The behaviour was read from the mod's public repository
(`YUNG-GANG/YUNGs-Better-Ocean-Monuments`, commit `1139c31` = **v4.1.2**, the
pack's version; `Common/src/main/java/…/world/processor/*.java` — the 1.21.4 and
later commits change method names only, `git diff 1139c31 HEAD -- …/processor/`
is 45 lines of `getMinBuildHeight()`→`getMinY()` and annotation removals, no
behaviour), and re-expressed as data. **No Java was copied or translated.**

| Jar processor | Game processor | Behaviour kept |
|---|---|---|
| `random_prismarine_slab_decoration_processor` | `horizon:pick` (`lime_concrete`, `redraw: true`) | `nextFloat()<0.4` → top slab, else `nextFloat()<0.8` → bottom slab, else air; both `waterlogged=true` |
| `random_dark_prismarine_slab_decoration_processor` | `horizon:pick` (`blue_concrete`, `redraw: true`) | same draws → dark prismarine top/bottom slab, else **water** |
| `sand_gravel_processor` | `minecraft:rule` | yellow stained glass → gravel |
| `random_oxidization_processor` | 4 × `horizon:pick` (`redraw: true`; `keep_properties` on the stairs and slab) | `nextFloat()<0.1` → exposed, else `<0.3` → weathered, else oxidized, for copper, cut copper, cut stairs, cut slab |
| `structure_void_processor` | `horizon:keep_world_block` (`purpur_slab`, `brown_wool`) | the world's block stays, and later processors see it |
| `air_processor` | `horizon:flood_air` | template air below sea level → water |
| `waterlog_processor` | `horizon:waterlog` | blocks with `waterlogged` set below sea level; chunk-edge fluids marked for postprocessing |
| `seagrass_processor` | `minecraft:rule` (3 rules) | red sandstone slab → `tall_seagrass[half=lower]`, end stone brick slab → `[half=upper]`, brick slab → `seagrass` |
| `random_sponge_processor` | `horizon:pick` (`orange_stained_glass`) | `nextFloat()<0.75` → wet sponge, else water |
| `leg_processor` | `horizon:yung_pillar` (`blue_stained_glass` → prismarine bricks, column prismarine bricks) | the glass becomes prismarine bricks and a bricks column runs down through air/fluids, only in the current chunk |

One documented difference: `horizon:yung_pillar` draws from the placement's
random for its output and column (`YungRandomizer`), where the Java processor
draws nothing; the column's blocks are the same, but the draw order of *later*
blocks in the same piece differs. The structure's shape is unaffected (proved:
the column is there in game).

`patches/data/c/tags/worldgen/biome/deep_ocean.json` restores the convention tag
the jar names with `"required": false` (four vanilla deep-ocean biomes). The
structure starts from `#minecraft:is_deep_ocean`; the `c:` tag keeps the mod's
compatibility intent for packs that rename oceans.

## Gaps (recorded, not faked)

- **Vanilla ocean monuments are not disabled.** The mod's
  `DisableVanillaMonumentsMixin` (config default `disableVanillaMonuments = true`)
  vetoes vanilla monuments by structure type. This pin has **no**
  `horizon:disables` (`grep -rn 'horizon:disables' ports/_shared/pins/horizon-1d63e0a`
  matches only `docs/modpacks.md`), so the closest data mechanism — replacing
  `data/minecraft/tags/worldgen/biome/has_structure/monument` with an empty list —
  was tried and **measured as a no-op**: the loader logs the replacement, and the
  vanilla monument still generates at the located site (122 sea lanterns / 6,848
  prismarine, the same as the run without the content). The tag patch was
  therefore **removed**; the port ships no file that claims a behaviour it does
  not have. Evidence:
  [`../_shared/evidence/betteroceanmonuments/probe-vanilla-monument-tag.log`](../_shared/evidence/betteroceanmonuments/probe-vanilla-monument-tag.log).
  `blocked(no-disables-api)`.
- **`PersistentTridentMixin`** (tridents in monument water persist) and
  **`LocateVanillaMonumentCommandMixin`** (a custom `/locate` message) are code
  behaviour with no content-pack form; omitted, not faked.
- **The mod's config (`disableVanillaMonuments`) is not carried.** Content mods
  have no config surface at this pin; with the disable gap above, the setting
  would have nothing to act on.
- **`data/yungsapi/tags/worldgen/structure/remove_magma_feature_in.json` is not
  shipped.** `yungsapi` is YUNG's API's namespace; a library maps to no Horizon
  API at this pin, the file is inert without its code, and two packs may not own
  one namespace. Kept in `patches/outside/` as the evidence.
- **`yungsapi` (required dependency) is not ported.** It is a library
  (`class = library`): the types this mod needs are read by the game itself
  (`yungsapi:yung_jigsaw` structures and `yungsapi:yung_single_element` pool
  elements — `horizon-world/src/worldgen/structure/jigsaw.rs`, `start.rs`), so
  nothing is lost by not porting it. Its own tiles/features are not this port's.
- **Structure spawn overrides** (guardians, `bounding_box: piece`) are carried
  and, since the 2026-11-25 slice, **observed in game**: the exact pin reads
  overrides from all content namespaces and `ctl entities` is the reader (the
  old "no ctl reader" note was wrong). `/place structure` writes blocks but no
  chunk structure references, so a placed monument cannot show the override;
  the observation uses the naturally generated start at `[-1456, ~, -1424]`
  (`tools/spawn-e2e.sh`, 68–70 guardians; 0 with the override stripped).

## Upstream defects fixed

**1. The carried guardian spawn override used 1.21.1 `minCount`/`maxCount`.**
The jar's `worldgen/structure/ocean_monument.json` names one `monster` spawn:
`{"type":"minecraft:guardian","weight":1,"minCount":1,"maxCount":3}`. The raw
carry copied that field unchanged. At the exact pin the game reads overrides
from **every content namespace** (so the family is expressible —
`…/native/source/0a875da…/crates/horizon-client/src/mobs/spawn_selection.rs:716-776`:
`for ns in fs::read_dir(root.join("data"))`, id `format!("{}:{}", ns, name)`),
but `parse_entries` (`…/horizon-client-render/src/biome.rs:26`) reads only
`count` (a number, `minecraft:constant`, or `min_inclusive`/`max_inclusive`).
`minCount`/`maxCount` are ignored and the group size silently collapses to
1..1 instead of the mod's 1..3. The port carries
`patches/data/betteroceanmonuments/worldgen/structure/ocean_monument.json`
with `"count": {"type":"minecraft:uniform","min_inclusive":1,"max_inclusive":3}`,
keeping the jar's type, weight and bounds. Evidence: the red static assertion
`FAIL: monster: spawn uses 1.21.1 minCount/maxCount that 26.3 ignores
(count=None); expected the jar's 1..3 in 26.3's `count`` before the patch, green
after (`tools/verify_content.py`); the in-game leg observed 68/70 guardians at
the natural monument and 0 with the override stripped. A user would otherwise
see single guardians instead of the mod's groups.

The jar is otherwise internally consistent: every pool element's `processors`
id resolves to the one processor list, every `target`/`pool` id in the 4,799
jigsaw blocks resolves to a carried pool, the biome tag's
`#minecraft:is_deep_ocean` exists in 26.3, and every template's 45 block ids
exist in 26.3. No balance number was touched.

## Content-format check (2026-11-18)

Publishing-format pass over the same carry: no behaviour change, no Rust, no hooks. The manifest
(`content/horizon-mod.toml`, also written by `tools/apply_patches.py`) is bumped to
`version = "0.2.0"` and the patch script now writes that version; every other field and comment is
unchanged. `tools/notice.py` still appends `LICENSE` and `LICENSE-NOTICE.md` to the delivered
archive.

- **Carry re-checked against `YungsBetterOceanMonuments-1.21.1-NeoForge-4.1.2.jar`:**
  `python3 tools/verify_content.py` → **PASS** (`_shared/evidence/betteroceanmonuments/carry-check.log`).
  Carried **82** jar files: **75 byte-identical**, **7 deliberately converted** — the loot table to the
  26.3 shape, 2 tags (biome and structure), the processor list (the 10 Java processors carried as 13
  types 26.3 reads: `horizon:flood_air`, `horizon:waterlog`, `horizon:keep_world_block`,
  `horizon:pick`, `horizon:yung_pillar`, vanilla rules) and 3 template pools (26.3 element shape).
  The reasons are in "Rewrites in the carried JSON" and "The hand patch" above; 1 jar entry is
  deliberately not carried (the `yungsapi` `remove_magma_feature_in` tag, kept in `patches/outside`).
- **Package rebuilt** with the campaign tool (`cargo horizon-mod build` in `content/`, then
  `tools/notice.py`) twice: the raw builds are byte-identical (SHA-256 `38deed7a…4734`), and the
  delivered `betteroceanmonuments.hmod` (port root) is **882,626 B**, SHA-256
  `7d96c43b53c11e687c018ab4114748708b90544e9d7a877106ea16d51555c52a`, **86 entries**.
- **Gates:** `cargo horizon-mod check betteroceanmonuments.hmod` → `betteroceanmonuments 0.2.0 (mod,
  API 0.2, both)` … `no code: content only, nothing to run`, exit 0. `cargo horizon-mod fits … --build
  nightly` answers *"… is a content mod, with no code to check against a build; `fits` doesn't
  apply."* and exits **2** — the tool's "not applicable" status for a content-only package, not a
  failure.
- **Licence unchanged: LGPL-3.0-only, rank 1 (copyleft)** — read from the jar's
  `META-INF/neoforge.mods.toml` (`license="LGPLv3"`) and its LGPLv3 text as `LICENSE`; publishable
  under the same licence with the complete corresponding source, and no separate asset licence.

### In-game leg — Nightly `0b14f8a` + launcher 0.2.78 (2026-11-18)

Run on the plain client the launcher exports at the SDK pin
(`~/.cache/horizon-e2e/0b14f8a/control/horizon-client`), with the port's own
`tools/e2e.sh` in a build-slot lease, scratch under `~/.cache/horizon-e2e/`:

- **Default: PASS + `EXIT:0`** (`_shared/evidence/betteroceanmonuments-e2e/e2e-launcher.log`):
  `PASS: betteroceanmonuments:ocean_monument locates from its carried structure set in the deep ocean; an unknown id is refused; /place structure puts its prismarine, sea lanterns, kelp, seagrass, wet sponges and copper in a chunk that held no water, the interior floods (9052 water), 1919 blocks are waterlogged and its chest rolls 27 stack(s) of the carried loot; the log has no worldgen problem`, `EXIT:0`.
- **Control (no `--dev-mod`, `CONTROL_FAIL=1`): fails as required**
  (`…-control.log`): `place betteroceanmonuments:ocean_monument -> There is no
  structure with type "betteroceanmonuments:ocean_monument"` → `FAIL: control: …`
  → `EXIT:1`.
- **`tools/e2e.sh` changes for this engine** (no assertion removed): scratch
  honours `E2E_TMP`; the chest check names the chest's carried `LootTable` with
  `/data get block` and opens it with `ctl interact`, because at `0b14f8a` loot
  is unpacked when a player opens the chest, not when the structure places it;
  `CONTROL_FAIL=1` was added for the control leg.

## Verification

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,none (no Rust change — the port is data; `rust-best-practices` was read before judging the carry toolchain's Rust sources)

Pin `1d63e0a5…` / horizon-mixins `5a64af93…`. Every build and e2e went through
`ports/tools/build-slot.sh`, `CARGO_INCREMENTAL=0`. Evidence:
[`../_shared/evidence/betteroceanmonuments/`](../_shared/evidence/betteroceanmonuments/).

| Check | Evidence |
|---|---|
| `horizon-port-pack check <jar>` | `Partly. 1 loot table, 75 worldgen files port; not 10 structure processors written in Java…`, exit 0; `check-cli.txt` |
| `horizon-port-pack carry work --resources …/26.3` | 83 carried files, 1 loot table upgraded, 75 worldgen files, 0 blocks/items/recipes, 0 outside; `carry-cli.txt`, `carry-report.json` |
| `python3 tools/verify_content.py` | **PASS**: counts match the jar (1 structure, 1 set, 13 pools, 1 processor list, 59 NBT, 1 loot, 1 biome tag, 3 lang), 67 pool elements of the two types the game reads, the 10 Java processors mapped to 13 game types in order, 59 palettes use only blocks 26.3 has, 4,799 jigsaw blocks, every loot item exists, every biome/tag reference resolves; `verify-content.txt` |
| `cargo-horizon-mod build` (pin) | `ports/betteroceanmonuments/betteroceanmonuments.hmod` — **882,625 B**, SHA-256 `687b7b9b35471e91388b9128220076feb405838534b9cc0f6ea355c00b33be81`, **86 entries**; reproducible: two rebuilds from `content/` give the same raw build `f79be07e…4f41`, and `tools/notice.py` makes both the delivered `687b7b9b…3be81` byte-for-byte; `hmod-info.txt`, `hmod-reproducibility.txt` |
| `cargo-horizon-mod check` | `betteroceanmonuments 0.1.0 (mod, API 0.2, both) … no code: content only, nothing to run`, unsigned, exit 0; `hmod-check.txt` |
| `tools/e2e.sh` (default) | **exit 0**, transcript below; `e2e-default.log` |
| `CONTROL=1 tools/e2e.sh` (no content) | **exit 0**: the structure cannot be located and cannot be placed, and the box holds no prismarine; `e2e-control.log` |
| `DRY_PROCESSORS=1 tools/e2e.sh` (raw carry) | **exit 0**: the same place is dry — 313 water / 97 waterlogged vs **8,978 / 1,919** with the processors; `e2e-dry-processors.log` |
| `SELFTEST=1 tools/e2e.sh` | **exit 1** with `FAIL: SELFTEST run: the false assertion (0 water) failed the run, as required`; `e2e-selftest.log` |
| `check-e2e-logs.py betteroceanmonuments --strict` | 5 logs, 0 missing exit, 0 bad exit |

The e2e runs on the **shared unmodded game at the pin**
(`ports/_shared/bin/horizon-1d63e0a5/`, `shared-bin.sh verify` green) with
`--dev-mod ports/betteroceanmonuments/content`: a content-only port has no
per-port game build. Placement is on **dry land** at chunk `128 128` (0 water in
the 32×32×32 read-back box before the place) — placing at the natural deep-ocean
site would start in water and prove nothing about `horizon:flood_air`. That is
this slice's answer to "ocean monuments are water-logged": **drain the box by
choosing a dry one** rather than draining the ocean, and then prove the water
that appears inside the monument came from the processor.

Transcript (abridged; the full log has every command and its reply):

```
launch (shared …/horizon-1d63e0a5, offscreen, creative, Overworld, --dev-mod content)
content mod loaded (no 'content mods not loaded')
locate betteroceanmonuments:ocean_monument -> The nearest betteroceanmonuments:ocean_monument is at [-1456, ~, -1424] (2054 blocks away)
locate betteroceanmonuments:not_a_structure -> Could not find a structure of type "betteroceanmonuments:not_a_structure" nearby
player in minecraft:overworld at [136.5,90.0,136.5], chunks settled
before: water=0 prismarine=0
reply: Generated structure "betteroceanmonuments:ocean_monument" at 128, 60, 128
after: {"minecraft:prismarine":6020,"minecraft:sea_lantern":15,"minecraft:water":8978,
        "minecraft:wet_sponge":15,"minecraft:kelp_plant":110,"minecraft:tall_seagrass":76,
        "minecraft:oxidized_copper":78,"minecraft:exposed_cut_copper":25,"minecraft:weathered_copper":27,…}
the monument's palette is there: 6020 prismarine, 15 sea lanterns, 15 wet sponges, 110 kelp plants
flood: the dry box went from 0 to 8978 water inside the monument
waterlog: 1919 blocks of the monument carry waterlogged=true
  509 x minecraft:prismarine_brick_slab[type=bottom,waterlogged=true]
  420 x minecraft:prismarine_slab[type=top,waterlogged=true]
  258 x minecraft:prismarine_stairs[facing=north,half=bottom,shape=straight,waterlogged=true]
ctl block 142 40 154 -> minecraft:sea_lantern
ctl block 128 40 140 -> minecraft:prismarine_brick_slab[type=top,waterlogged=true]
ctl block 141 40 128 -> minecraft:prismarine
ctl block 128 40 128 -> minecraft:water[level=0]
ctl container 168 43 128 -> 27 item stack(s)
the monument's chest holds 27 stack(s) from the carried loot table
the log has no betteroceanmonuments worldgen problem
PASS: … the interior floods (8978 water), 1919 blocks are waterlogged and its chest rolls 27 stack(s) of the carried loot
EXIT:0
```

The `DRY_PROCESSORS=1` counterfactual (the same content with
`{"processors": []}`, i.e. exactly what the raw carry produces):

```
without the processor list: water=313, waterlogged=97 (the templates' own water only)
PASS: the ten carried processors are what place the water and waterlog the blocks
EXIT:0
```

The `SELFTEST=1` leg that proves the placement assertion can fail:

```
the placed monument holds 8978 water; this run asserts 0
FAIL: SELFTEST run: the false assertion (0 water) failed the run, as required
EXIT:1
```

Re-run with:

```sh
eval "$(ports/tools/shared-bin.sh env)"
ports/betteroceanmonuments/tools/e2e.sh                 # PASS, exit 0
CONTROL=1 ports/betteroceanmonuments/tools/e2e.sh       # PASS, exit 0
DRY_PROCESSORS=1 ports/betteroceanmonuments/tools/e2e.sh# PASS, exit 0
SELFTEST=1 ports/betteroceanmonuments/tools/e2e.sh      # FAIL, exit 1
```

## Slice 0.2.1 — guardian spawn override (2026-11-25)

**Family and gate.** From this port's own gap list: *"Structure spawn overrides
(guardians, `bounding_box: piece`) are carried in the structure JSON; the e2e
does not wait for a natural spawn to appear (no `ctl` reader for them)"*. The
schema was gated **first** against the exact pin source
(`/home/adlf/.cache/horizon-e2e/root/data/horizon-launcher/native/source/0a875da…`):
`mobs/spawn_selection.rs:716-776` now iterates every namespace under `data/`
and keys overrides `namespace:name`, so `betteroceanmonuments:ocean_monument`
is loadable; `mobs/spawn_selection.rs:847-860` gates on `in_piece` for
`bounding_box: piece`; `horizon-client-render/src/biome.rs:26` `parse_entries`
reads `count`. Gate **PASS**; the carried `minCount`/`maxCount` was the defect
fixed above.

**Red (verbatim, before the patch):**
`FAIL: monster: spawn uses 1.21.1 minCount/maxCount that 26.3 ignores (count=None); expected the jar's 1..3 in 26.3's `count`` — `python3 tools/verify_content.py`, exit 1. Green after the patch: `ok: structure: monster override carries minecraft:guardian weight 1 with the jar's 1..3 count in 26.3's count shape` and `PASS: carried content matches the jar and every id resolves in 26.3`.

**Build and gates** (all through `ports/tools/build-slot.sh`, `CARGO_INCREMENTAL=0`;
content-only so `cargo`/clippy/unit logs do not apply):

| Check | Result | Evidence |
|---|---|---|
| `tools/apply_patches.py` (rebuild content from carry + 3 patches) | `content assembled: 82 carried files + the manifest and 3 patches`; `patches applied and verified` | console + `patches/data/.../ocean_monument.json` |
| `tools/verify_content.py` | **PASS** (jar counts, 67 pool elements, 13 processors, 59 templates, 26.3 guardian `count`) | `e2e-*/e2e-placement-default.log` head |
| `cargo horizon-mod build` (twice, `BUILD_LOCAL=1`) | raw SHA `2707974584d7…b00` both runs; delivered 0.2.1 **882,626 B**, SHA-256 `44284976fb301b54f645e71134f8521eb32413e095e3058c690f00cb7533d6a1`, **86 entries** | `build-0.2.1.log` |
| `cargo horizon-mod check betteroceanmonuments.hmod` | `betteroceanmonuments 0.2.1 (mod, API 0.2, both)` … `no code: content only, nothing to run`, `check_exit=0` | `check-0.2.1.log` |
| `cargo horizon-mod fits … --build nightly` | *"a content mod … `fits` doesn't apply"*, `fits_exit=2` (the documented content-only marker, not a failure) | `check-0.2.1.log` |
| `verify-sdk-package.py betteroceanmonuments` | **1/1 package(s) verified** (package/check/fits/skills) | console |
| `check-e2e-logs.py betteroceanmonuments-e2e --strict` | **logs=12 ok=12 missing-exit=0 bad-exit=0** | console |
| `check-e2e-logs.py betteroceanmonuments --strict` | **logs=4 ok=4 missing-exit=0 bad-exit=0** | console |

**In-game legs** — two harnesses, both in slot leases, every command and reply
in the log:

- `tools/spawn-e2e.sh` on the **exact-pin control client**
  (`~/.cache/horizon-e2e/0a875da/control/{horizon-client,horizon-ctl}`) and that
  build's prepared 26.3 root. The shipped `shared-bin.sh env` pair is the
  **historical `1d63e0a`** binary (`BUILD-INFO.json`), whose loader is
  namespace-blind, so it cannot observe this family; the exact-pin pair is the
  same kind of plain client the earlier slice used. The old
  `/home/adlf/Desktop/horizon/.local/horizon-client/26.3` resources root also
  fails content loading today (`resource packs failed to load … block-tags.json
  … using the default resources`, `EXIT:3`); the pin's prepared root works.
  - default: `guardian observe 1: 68`, `PASS: the carried spawn override puts
    68 guardian(s) in the naturally generated monument's piece`, **EXIT:0**
    (`e2e-guardians-default.log`).
  - `CONTROL_FAIL=1`: `locate … -> Could not find a structure of type
    "betteroceanmonuments:ocean_monument" nearby`, `FAIL: control: without
    --dev-mod …`, **EXIT:1** (`e2e-guardians-control.log`).
  - `NO_SPAWN_OVERRIDE=1`: 24 observations of 0 guardians, `PASS: without the
    carried spawn override no guardians spawn …`, **EXIT:0**
    (`e2e-guardians-no-override.log`).
  - `SELFTEST=1`: `guardians at the natural monument: 70`, `FAIL: SELFTEST run:
    the false assertion (0 guardians) failed the run, as required`, **EXIT:1**
    (`e2e-guardians-selftest.log`).
  - `SPAWN_PROBE=1`: 69 guardians, no assertion, EXIT:0
    (`e2e-spawn-natural-probe.log`; diagnostic).
- `tools/e2e.sh` regression on the shipped shared game with the pin's prepared
  resources: placement default **PASS/EXIT:0** (flood 9,047 water, 1,919
  waterlogged, 25 loot stacks), `CONTROL_FAIL=1` **FAIL/EXIT:1**,
  `DRY_PROCESSORS=1` **PASS/EXIT:0** (313 water / 97 waterlogged),
  `SELFTEST=1` **FAIL/EXIT:1** (`e2e-placement-*.log`). A `/place structure`
  start has no chunk structure references, so the placement harness cannot
  observe spawns; that is why the guardian family has its own leg.

**Parity coverage (every carried family):**

| Family | Status | Assertion / reason |
|---|---|---|
| structure `ocean_monument` + `yung_jigsaw` type | tested | `locate` finds it; unknown id refused (`e2e-placement-default.log`) |
| structure set (50/20, salt) | tested (two sites, 2026-11-25) | `locate` from spawn -> `[-1456, ~, -1424]`, from the teleported origin -> `[14752, ~, 14656]`: 22,831 blocks apart (>= the 800-block/50-chunk spacing); with spacing 200/separation 190 both origins find the **same** start (0 apart). Unknown id refused. |
| 13 template pools / 59 NBT / 4,799 jigsaw blocks | tested | static counts + `/place structure` places 6,020 prismarine / 15 lanterns |
| processor list (10 Java → 13 game types) | tested | flood 9,047 water, 1,919 waterlogged; `DRY_PROCESSORS` 313 / 97 |
| loot table `upper_side_chamber` | tested | chest names the carried table, opens with 25 stacks |
| biome/structure tags, `c:deep_ocean` | tested | start is in the carried deep-ocean tag (static + `locate`) |
| guardian `spawn_overrides` | tested (0.2.1) | 68/70 guardians at the natural start; 0 with the override stripped |
| `on_ocean_explorer_maps` tag | not observed | carried, inert without a map-structure oracle in `ctl` |
| lang files (3) | tested (static) | `verify_content.py` counts 3; config keys are inert at this pin |
| vanilla monument suppression | `blocked(no-disables-api)` | measured no-op at this pin; do not retry without a repin |
| `PersistentTridentMixin`, `/locate` message, config | not ported | code behaviour, no content-pack form |
| `yungsapi` tag + library | not ported | foreign library namespace, inert without its code |

**Publishing:** held. This is a continuation of an entry the campaign owns;
per the brief there were **no registry or PR API calls** and no version is
published here. The orchestrator appends 0.2.1 with the digest above.

## Slice boundary (what this slice is, and what is left)

**Carried and proved:** the one structure and its set, 13 pools, 59 templates,
the ten processors, the biome/structure tags, the loot table, the lang files,
the monument's placement/flooding/waterlogging/decoration/loot, and (from 0.2.1)
its guardian spawn override in game.

**Left for a later slice:** disabling vanilla monuments when the pin grows a
`horizon:disables` (or the campaign rules that the tag route *should* work);
the `on_ocean_explorer_maps` tag only if a map-structure oracle appears; the
`yungsapi` file if the library is ever ported. The structure set's 50/20
spacing was proved from two origins on 2026-11-25 (below) and is no longer a
gap.

## Slice — structure-set spacing from two origins (evidence-only, 2026-11-25)

**Family and gate.** From this port's own gap line: *"the structure set's 50/20
spacing as a two-site `locate` assertion"*. Gated **first** that `locate
structure` can be driven from a second origin. Harness `tools/spacing-e2e.sh`
runs on the **exact-pin control client**
(`~/.cache/horizon-e2e/0a875da/control/{horizon-ctl,horizon-client}`) with the
complete pin-matched 26.3 root via `RES`
(`…/horizon-launcher/versions/nightly-2026-11-20-0a875da/.local/horizon-client/26.3`):
the shipped `shared-bin.sh env` pair is the namespace-blind historical
`1d63e0a` binary, and the default prepared root lacks `block-tags.json`.
Source gate: `cmd_locate` reads `source_position()`
(`…/commands/mod.rs:3703-3758`) which falls back to the player's position when
no `command_source` is set, and searches `radius=100` placement sectors
(`…/generator_structures.rs:868-909`) — 100 cells of `spacing` chunks.

**Gate — PASS** (`e2e-spacing-gate.log`, `EXIT:0`, verbatim): A from spawn,
`The nearest betteroceanmonuments:ocean_monument is at [-1456, ~, -1424] (2053
blocks away)`; after `ctl tp 14544 70 14576` the player reads
`[14544.0,56.8689,14576.0]` and B,
`The nearest betteroceanmonuments:ocean_monument is at [14752, ~, 14656] (222
blocks away)`. Two distinct starts, so the console-origin `ctl command` route
is driven by the teleport. The `ctl chat` route answers with no `chat` array at
this pin and is not used. A gate-only run at the first attempt with a 1,600-block
offset returned the **same** start from both origins; the gate was corrected to
teleport 1,000 chunks (20 cells) away, not suppressed.

**Red verbatim.** Unmodded control (`e2e-spacing-control.log`, `EXIT:1`):
`A ctl command "locate structure betteroceanmonuments:ocean_monument" -> Could
not find a structure of type "betteroceanmonuments:ocean_monument" nearby` and
`FAIL: control: without --dev-mod betteroceanmonuments:ocean_monument is
unknown, so the default run's two starts are the package's`. Inverted
`SELFTEST=1` (`e2e-spacing-selftest.log`, `EXIT:1`): `the two starts are 22831
blocks apart; this run asserts < 800`, then `FAIL: SELFTEST run: the false
assertion (separation < spacing) failed the run, as required`.

**Legs** (each a separate blocking `ports/tools/build-slot.sh run --job
bom-spacing-* --port ports/betteroceanmonuments --step e2e` lease; no compile —
content-only, `cargo_exit` does not apply):

| Leg | Result | Evidence / assertion |
|---|---|---|
| default | PASS `EXIT:0` | `e2e-spacing-default.log`: starts `[-1456, ~, -1424]` and `[14752, ~, 14656]`, distinct in X and Z, **22,831 blocks apart >= 800** (50 chunks × 16) |
| `CONTROL_FAIL=1` | FAIL `EXIT:1` | `e2e-spacing-control.log`: the monument is unknown without `--dev-mod` (verbatim above) |
| `SPACING_CHANGED=1` | PASS `EXIT:0` | `e2e-spacing-spacing-changed.log`: spacing 200 / separation 190 copy, both origins locate `[-3088, ~, 3216]` — **0 blocks apart** |
| `SELFTEST=1` | FAIL `EXIT:1` | `e2e-spacing-selftest.log`: inverted assertion fails (verbatim above) |

The counterfactual is the load-bearing proof: with one start per 200-chunk cell
and an offset < 10 chunks, the second origin (100 chunks away) stays in the
**same** placement cell, so both locates find the same start; the carried 50/20
set places a second start 22,831 blocks away. The observed separation is caused
by the carried `spacing`, not by seed luck.

**Verdict — evidence-only.** No product bytes changed: the delivered
`betteroceanmonuments.hmod` is still **882,626 B**, SHA-256
`44284976fb301b54f645e71134f8521eb32413e095e3058c690f00cb7533d6a1`, **86
entries**. No version bump, no repack, no `[[versions]]` record and no
registry/PR call. `verify-sdk-package.py betteroceanmonuments` → **1/1**;
`cargo horizon-mod fits` → *"YUNG's Better Ocean Monuments is a content mod …
`fits` doesn't apply."*, `fits_exit=2` (the documented content-only marker);
`check-e2e-logs.py betteroceanmonuments-e2e --strict` → **logs=17 ok=17
missing-exit=0 bad-exit=0**.

## Artifacts

- `betteroceanmonuments.hmod` — the delivered package, version **0.2.1**,
  **882,626 B**, SHA-256
  `44284976fb301b54f645e71134f8521eb32413e095e3058c690f00cb7533d6a1`, 86 entries
  (86 = 84 content files + `LICENSE` + `LICENSE-NOTICE.md`). Rebuilt at port
  version 0.2.0 on 2026-11-18 (`7d96c43b…55c52a`); the 0.2.1 change is the
  26.3 guardian `count` shape and the version string — all other archive
  entries are byte-identical. The pre-0.2.0 package was 882,625 B,
  `687b7b9b…be81`.
- `content/` — the folder content mod (`horizon-mod.toml`, `assets/`, `data/`);
  `work/` — the carry work directory (inventory + jar path + carried tree) and
  `patches/` — the hand patches and the `yungsapi` file kept outside.
- `tools/` — `apply_patches.py` (rebuild `content/` from a fresh carry),
  `verify_content.py` (+ `nbt.py`), `e2e.sh` (placement families), `spawn-e2e.sh`
  (guardian family on the exact-pin client), `spacing-e2e.sh` (two-origin
  spacing family, gate + four modes), `run-spacing-legs.sh` (drives those four
  modes in separate leases), `build-package.sh`, `notice.py`,
  `probe-vanilla-monument-tag.sh`.
- `FINDINGS.md`, `PLAN.md`, `compatibility.json`, `LICENSE`, `LICENSE-NOTICE.md`.
- `ports/_shared/evidence/betteroceanmonuments/` — the logs and JSON above.
- `ports/_shared/evidence/betteroceanmonuments-e2e/` — the guardian and
  placement legs plus `e2e-spacing-{gate,default,control,spacing-changed,
  selftest}.log` (five logs, strict audit above).
