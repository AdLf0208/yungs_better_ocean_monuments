#!/usr/bin/env bash
# Evidence for the recorded gap: "vanilla ocean monuments are not disabled".
#
# The mod's `DisableVanillaMonumentsMixin` (config default
# `disableVanillaMonuments = true`) vetoes vanilla monuments by structure type.
# The pin has no `horizon:disables` (`grep -rn 'horizon:disables'` matches only
# `docs/modpacks.md`), so the closest supported data mechanism is replacing
# `data/minecraft/tags/worldgen/biome/has_structure/monument` with an empty
# list. This probe measures whether that actually stops generation: it launches
# a **temporary content copy that adds that tag**, locates the vanilla monument,
# generates the chunks around the site and counts the monument's own blocks.
#
# Measured 2026-11-18 (both runs, seed 20261105): without the content 122 sea
# lanterns / 6,846 prismarine at the site; with the empty tag 124 / 6,730 at
# its own located site. The tag is a no-op for generation, so the port does not
# ship it and records the gap instead.
set -euo pipefail

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/betteroceanmonuments
SHARED=${SHARED:-$CLONE/ports/_shared/bin/horizon-1d63e0a5}
CTL=${CTL:-$SHARED/horizon-ctl}
GAME=${GAME:-$SHARED/horizon-client}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
WITH_TAG=${WITH_TAG:-1}
SCRATCH=$(mktemp -d /tmp/opencode/bom-monument-probe.XXXXXX)
SOCK=$SCRATCH/ctl.sock
export HORIZON_HOME=$SCRATCH/game HORIZON_LAUNCHER_HOME=$SCRATCH/launcher \
       XDG_DATA_HOME=$SCRATCH/data XDG_CONFIG_HOME=$SCRATCH/config HORIZON_NO_AUDIO=1
cd "$SCRATCH"
ctl() { "$CTL" --socket "$SOCK" "$@"; }
cleanup() { rc=$?; ctl quit >/dev/null 2>&1 || true; sleep 1; rm -rf "$SCRATCH" 2>/dev/null || true; echo "EXIT:$rc"; }
trap cleanup EXIT

DEV=()
if [ "$WITH_TAG" = 1 ]; then
    cp -a "$PORT/content" "$SCRATCH/content-tag"
    mkdir -p "$SCRATCH/content-tag/data/minecraft/tags/worldgen/biome/has_structure"
    printf '{ "replace": true, "values": [] }\n' \
        > "$SCRATCH/content-tag/data/minecraft/tags/worldgen/biome/has_structure/monument.json"
    DEV=(--dev-mod "$SCRATCH/content-tag")
    echo "content: a copy with an empty has_structure/monument tag"
else
    echo "content: none"
fi

"$CTL" --socket "$SOCK" launch --game "$GAME" --world BomMonumentProbe --seed 20261105 \
    --creative --offscreen --wait --game-dir "$SCRATCH/game" --resources "$RES" \
    "${DEV[@]}" > /dev/null
ctl wait-ready 300

if [ "$WITH_TAG" = 1 ]; then
    for _ in $(seq 1 40); do
        ctl logs --lines 4000 2>/dev/null | grep -q "content from 1 mod(s)" && break
        ctl wait 10 >/dev/null
    done
    ctl logs --lines 4000 | grep -i "has_structure/monument" || true
fi

LOCATE=$(ctl command "locate structure minecraft:monument" | jq -r '.chat[0]')
echo "locate minecraft:monument -> $LOCATE"
VX=$(echo "$LOCATE" | sed -E 's/.*at \[(-?[0-9]+), ~, (-?[0-9]+)\].*/\1/')
VZ=$(echo "$LOCATE" | sed -E 's/.*at \[(-?[0-9]+), ~, (-?[0-9]+)\].*/\2/')
if [ "$VX" = "$LOCATE" ] || [ -z "$VX" ]; then
    echo "no vanilla monument site to scan"
    exit 0
fi
ctl command "forceload add $((VX - 64)) $((VZ - 64)) $((VX + 64)) $((VZ + 64))" >/dev/null
ctl command "tp @s $((VX + 2)).5 120 $((VZ + 2)).5" >/dev/null
ctl wait-ready 400 >/dev/null
ctl wait 100 >/dev/null

LANTERNS=0; PRISM=0
for y in 30 46 62; do
    for hx in 0 32; do
        REPLY=$(ctl blocks $((VX - 32 + hx)) "$y" $((VZ - 32)) $((VX - 1 + hx)) $((y + 15)) $((VZ + 31)))
        LANTERNS=$((LANTERNS + $(echo "$REPLY" | jq -r '.counts["minecraft:sea_lantern"] // 0')))
        PRISM=$((PRISM + $(echo "$REPLY" | jq -r '.counts["minecraft:prismarine"] // 0')))
    done
done
echo "vanilla monument at the located site: $LANTERNS sea lanterns, $PRISM prismarine"
