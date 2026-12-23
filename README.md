# YUNG's Better Ocean Monuments — Horizon port

A content (`.hmod`) port of **[YUNG's Better Ocean Monuments
4.1.2](https://github.com/YUNG-GANG/YUNGs-Better-Ocean-Monuments)** for Minecraft
Java **26.3** on **Horizon** (originally built at `1d63e0a5`, re-gated at
`7ec3f5b4`).

The mod is worldgen: one deep-ocean jigsaw structure, 13 template pools, 59
structure templates, one loot table, and **ten Java structure processors** that
flood the monument's interior with water, waterlog its slabs and stairs and
decorate it (prismarine slabs, oxidised copper, seagrass, sponges, legs). This
port carries the data unchanged and expresses the processors as the game's own
processor types (`horizon:flood_air`, `horizon:waterlog`,
`horizon:keep_world_block`, `horizon:pick`, `horizon:yung_pillar`,
`minecraft:rule`). It has **no code**.

## Install

`betteroceanmonuments.hmod` (in this directory) is the package. In game it is a
content mod: `--dev-mod betteroceanmonuments.hmod` or the launcher's Mods page.

## What it does

- `/locate structure betteroceanmonuments:ocean_monument` finds one in the deep
  ocean (spacing 50, separation 20, salt 784827271 — the jar's numbers).
- The monument generates drowned, as the mod intends: its interior fills with
  water below sea level, its slabs, stairs, walls and chests are waterlogged, its
  placeholder blocks become prismarine slabs, oxidised copper, gravel, seagrass
  and sponges, and its blue-glass "legs" grow prismarine columns down to the sea
  floor.
- Its chest rolls `betteroceanmonuments:chests/upper_side_chamber`.
- Vanilla ocean monuments are disabled, the mod's default: the package empties
  `minecraft:required_ocean_monument_surrounding`, the biome tag the Monument
  start branch requires around a start, so no vanilla monument starts and
  `/locate minecraft:monument` reaches none (proved in game against a run
  without the package).

## What it does not do (see `notes.md`)

- The trident persistence mixin, the `/locate` message mixin and the
  `disableVanillaMonuments` toggle need native code (`blocked(kind-cannot-change)`,
  `blocked(no-projectile-despawn-hook)`): this id is a content mod and the
  registry kind cannot change. The toggle's default behaviour is what the tag
  override carries.
- The `on_ocean_explorer_maps` tag is carried but not observed in game
  (`blocked(no-ctl-map-structure-oracle)`), and the `yungsapi`
  `remove_magma_feature_in` tag is not shipped
  (`blocked(yungsapi-not-ported)`).

## Licence

**LGPL-3.0-only**, the same as the original: the jar's `META-INF/neoforge.mods.toml`
declares `license = "LGPLv3"` and ships the GNU LGPL v3 text, which is this
port's `LICENSE`. `LICENSE-NOTICE.md` names the upstream, its authors
(YUNGNICKYOUNG, Tera) and what was carried. Both texts travel inside the
package too (`data/betteroceanmonuments/licence/{copying,notice}.txt`). The
complete corresponding source is this directory (`content/`, `patches/`,
`tools/`, `notes.md`, `FINDINGS.md`).

The port is **local-only** until the campaign maintainer approves publishing
(ARCHITECTURE.md §8).

## Verify it

```sh
python3 tools/verify_content.py            # carried data vs the jar, ids vs 26.3
tools/e2e.sh                               # the in-game proof (PASS, EXIT:0)
CONTROL=1 tools/e2e.sh                     # without the content: nothing of ours
DRY_PROCESSORS=1 tools/e2e.sh              # the raw carry: dry and not waterlogged
SELFTEST=1 tools/e2e.sh                    # a false assertion must fail (EXIT:1)
```
