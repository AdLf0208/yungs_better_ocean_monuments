#!/usr/bin/env bash
# Guardian spawn-override in-game leg for the YUNG's Better Ocean Monuments
# content port. Run inside a build-slot lease, with CTL/GAME/RES pointed at the
# exact-pin (0a875da) control client and its prepared 26.3 resources:
#
#   CTL=…/0a875da/control/horizon-ctl GAME=…/0a875da/control/horizon-client \
#   RES=…/nightly-2026-11-20-0a875da/.local/horizon-client/26.3 \
#   ports/tools/build-slot.sh run --job bom-spawn --port ports/betteroceanmonuments \
#       --step e2e -- tools/spawn-e2e.sh
#
# Modes:
#   default              the structure's natural start sits in carried deep
#                        ocean; guardians spawn in its piece -> PASS + EXIT:0.
#   NO_SPAWN_OVERRIDE=1  same content with `spawn_overrides` removed; no
#                        guardians -> PASS + EXIT:0 (counterfactual).
#   CONTROL_FAIL=1       no --dev-mod; the structure cannot be located ->
#                        FAIL + EXIT:1 (the differential).
#   SELFTEST=1           the default run, then the assertion is inverted ->
#                        FAIL + EXIT:1 (proves the assertion can fail).
#   SPAWN_PROBE=1        print the guardian count, no assertion -> EXIT:0.
set -euo pipefail

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/betteroceanmonuments
CTL=${CTL:?set CTL to the exact-pin horizon-ctl}
GAME=${GAME:?set GAME to the exact-pin horizon-client}
RES=${RES:?set RES to the exact-pin prepared 26.3 resources}
NO_SPAWN_OVERRIDE=${NO_SPAWN_OVERRIDE:-0}
CONTROL_FAIL=${CONTROL_FAIL:-0}
SELFTEST=${SELFTEST:-0}
SPAWN_PROBE=${SPAWN_PROBE:-0}
SEED=20261105
MONUMENT=betteroceanmonuments:ocean_monument

[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -f "$PORT/content/horizon-mod.toml" ] || { echo "missing content mod" >&2; exit 1; }

say() { echo "== $* =="; }
fail() { echo "FAIL: $*" >&2; exit 1; }
ctl() {
    local out rc
    out=$("$CTL" --socket "$SOCK" "$@")
    rc=$?
    if [ "$rc" -ne 0 ]; then
        echo "ctl failed (exit $rc): $*" >&2
        echo "$out" >&2
        return "$rc"
    fi
    echo "$out"
}
chat() { jq -r '.chat[0] // ""'; }

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}/bom-spawn-home.XXXXXX")
SOCK=$SCRATCH/ctl.sock
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
cd "$SCRATCH"

DEV_MOD=$PORT/content
if [ "$NO_SPAWN_OVERRIDE" = 1 ]; then
    DEV_MOD=$SCRATCH/content-no-spawn
    cp -a "$PORT/content" "$DEV_MOD"
    python3 - "$DEV_MOD/data/betteroceanmonuments/worldgen/structure/ocean_monument.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d.pop("spawn_overrides", None)
with open(p, "w") as f:
    json.dump(d, f)
PY
    echo "counterfactual content: $DEV_MOD (no spawn_overrides)"
fi
if [ "$CONTROL_FAIL" = 1 ]; then
    DEV_MOD=""
fi

cleanup() {
    rc=$?
    if [ "$rc" -ne 0 ] && [ -d "$SCRATCH" ]; then
        ctl logs --lines 4000 2>/dev/null | grep -iE 'content|betterocean|guardian|spawn' | tail -25 || true
    fi
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$rc"
}
trap cleanup EXIT

LAUNCH_ARGS=(--game "$GAME" --world BomSpawnE2E --seed "$SEED" --creative --offscreen --wait
             --game-dir "$SCRATCH/game" --resources "$RES")
if [ -n "$DEV_MOD" ]; then
    say "launch (exact-pin control client, --dev-mod content)"
    LAUNCH_ARGS+=(--dev-mod "$DEV_MOD")
else
    say "launch (exact-pin control client, no content mod)"
fi
"$CTL" --socket "$SOCK" launch "${LAUNCH_ARGS[@]}" > "$SCRATCH/launch.json"
jq -c '{dimension, creative, ok: .launch.ok}' "$SCRATCH/launch.json"
ctl wait-ready 300

say "locate the naturally generated start (spawn overrides need a real start)"
FOUND=$(ctl command "locate structure $MONUMENT" | chat)
echo "locate $MONUMENT -> $FOUND"
if [ "$CONTROL_FAIL" = 1 ]; then
    case "$FOUND" in
        "Could not find"*) ;;
        *) fail "control: the monument was located without the content mod: $FOUND" ;;
    esac
    fail "control: without --dev-mod the carried monument is unknown, so the default run's guardians are the package's"
fi
case "$FOUND" in
    "The nearest $MONUMENT is at ["*) ;;
    *) fail "the carried structure set did not locate the monument: $FOUND" ;;
esac
X=$(echo "$FOUND" | sed -E 's/.*at \[(-?[0-9]+),.*/\1/')
Z=$(echo "$FOUND" | sed -E 's/.*, (-?[0-9]+)\] .*/\1/')
echo "natural start at x=$X z=$Z"

say "stand in the generated monument and let natural spawn attempts run"
ctl command "forceload add $((X - 8)) $((Z - 8)) $((X + 8)) $((Z + 8))" >/dev/null
ctl command "tp @s $X 70 $Z" >/dev/null
ctl wait-ready 300 >/dev/null
ctl wait 40 >/dev/null

ENT='{"entities":[]}'
GUARDIANS=0
for attempt in $(seq 1 24); do
    # Clear ambient monsters so the category cap cannot suppress a spawn.
    ctl command "kill @e[type=minecraft:zombie,distance=..96]" >/dev/null 2>&1 || true
    ctl command "kill @e[type=minecraft:skeleton,distance=..96]" >/dev/null 2>&1 || true
    ctl command "kill @e[type=minecraft:creeper,distance=..96]" >/dev/null 2>&1 || true
    ENT=$(ctl entities 96 minecraft:guardian)
    GUARDIANS=$(echo "$ENT" | jq -r '.entities | length')
    echo "guardian observe $attempt: $GUARDIANS"
    [ "$GUARDIANS" -ge 1 ] && break
    if [ "$SPAWN_PROBE" = 1 ] && [ "$attempt" -ge 3 ]; then
        break
    fi
    ctl wait 200 >/dev/null
done
echo "ctl entities 96 minecraft:guardian -> $(echo "$ENT" | jq -c '[.entities[] | {id, type, kind}]')"
echo "guardians at the natural monument: $GUARDIANS"
if [ "$SPAWN_PROBE" = 1 ]; then
    echo "SPAWN_PROBE: $GUARDIANS guardian(s) observed; no assertion"
    exit 0
fi
if [ "$SELFTEST" = 1 ]; then
    echo "the natural monument holds $GUARDIANS guardians; this run asserts 0"
    [ "$GUARDIANS" -eq 0 ] || fail "SELFTEST run: the false assertion (0 guardians) failed the run, as required"
    fail "SELFTEST run did not fail: the assertion is vacuous"
fi
if [ "$NO_SPAWN_OVERRIDE" = 1 ]; then
    [ "$GUARDIANS" -eq 0 ] || fail "without spawn_overrides $GUARDIANS guardians still spawned"
    echo "PASS: without the carried spawn override no guardians spawn at the natural monument"
    exit 0
fi
[ "$GUARDIANS" -ge 1 ] || fail "the monument's carried spawn override produced no guardians"
echo "PASS: the carried spawn override puts $GUARDIANS guardian(s) in the naturally generated monument's piece"
exit 0
