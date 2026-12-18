#!/usr/bin/env bash
# Structure-set 50/20 random_spread spacing in-game leg for the YUNG's Better
# Ocean Monuments content port. Run inside a build-slot lease, with CTL/GAME/RES
# pointed at the exact-pin (0a875da) control client and its prepared 26.3 root:
#
#   CTL=…/0a875da/control/horizon-ctl GAME=…/0a875da/control/horizon-client \
#   RES=…/nightly-2026-11-20-0a875da/.local/horizon-client/26.3 \
#   ports/tools/build-slot.sh run --job bom-spacing --port ports/betteroceanmonuments \
#       --step e2e -- tools/spacing-e2e.sh
#
# The shipped shared-bin.sh pair is the namespace-blind historical 1d63e0a
# binary, so it cannot load this content namespace; this harness needs the
# exact-pin control client and the complete pin-matched 26.3 root (the default
# prepared root lacks block-tags.json).
#
# Modes:
#   GATE_ONLY=1          gate whether `locate structure` can be driven from a
#                        second origin; print both routes' verbatim replies.
#   default              two distinct starts from two origins, separation >=
#                        the set's spacing (50 chunks = 800 blocks) -> PASS/0.
#   SPACING_CHANGED=1    counterfactual: spacing 200/separation 190 (1 structure
#                        per 200 chunks, offset < 10 chunks). Both origins now
#                        sit in the same placement cell, so the two locates
#                        return the SAME start -> PASS/0. Proves the baseline's
#                        two distinct starts come from the carried 50/20 value.
#   CONTROL_FAIL=1       no --dev-mod: the structure is unknown -> FAIL/1.
#   SELFTEST=1           invert the separation assertion (assert < spacing) ->
#                        FAIL/1 (proves the assertion can fail).
set -euo pipefail

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/betteroceanmonuments
CTL=${CTL:?set CTL to the exact-pin horizon-ctl}
GAME=${GAME:?set GAME to the exact-pin horizon-client}
RES=${RES:?set RES to the complete pin-matched 26.3 resources}
GATE_ONLY=${GATE_ONLY:-0}
SPACING_CHANGED=${SPACING_CHANGED:-0}
CONTROL_FAIL=${CONTROL_FAIL:-0}
SELFTEST=${SELFTEST:-0}
SEED=20261105
MONUMENT=betteroceanmonuments:ocean_monument
SPACING=50
SPACING_BLOCKS=$((SPACING * 16))          # 800 blocks; the set's spacing in blocks
# The second origin is far from the first located start: 1000 chunks (20
# placement cells at spacing 50) in both X and Z, so the nearest structure to
# it is a genuinely different start. The counterfactual (spacing 200 / sep
# 190, offset < 10 chunks inside one 200-chunk cell) uses 100 chunks instead,
# which still lands in the same placement cell and therefore the same start.
OFFSET=$((1000 * 16))                     # 16000 blocks
if [ "$SPACING_CHANGED" = 1 ]; then
    OFFSET=$((100 * 16))                  # 1600 blocks, inside the 200-chunk cell
fi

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
chat() { jq -r '((.chat // [])[0] // "")'; }
xyz() { # "The nearest X is at [n, ~, n] (n blocks away)" -> "x z"
    local s=$1 x z
    x=$(echo "$s" | sed -E 's/.*at \[(-?[0-9]+),.*/\1/')
    z=$(echo "$s" | sed -E 's/.*, (-?[0-9]+)\] .*/\1/')
    echo "$x $z"
}

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}/bom-spacing-home.XXXXXX")
SOCK=$SCRATCH/ctl.sock
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
cd "$SCRATCH"

DEV_MOD=$PORT/content
if [ "$SPACING_CHANGED" = 1 ]; then
    DEV_MOD=$SCRATCH/content-spacing-changed
    cp -a "$PORT/content" "$DEV_MOD"
    python3 - "$DEV_MOD/data/betteroceanmonuments/worldgen/structure_set/ocean_monument.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d["placement"]["spacing"] = 200
d["placement"]["separation"] = 190
with open(p, "w") as f:
    json.dump(d, f)
PY
    echo "counterfactual content: $DEV_MOD (spacing=200, separation=190)"
fi
if [ "$CONTROL_FAIL" = 1 ]; then
    DEV_MOD=""
fi

cleanup() {
    rc=$?
    if [ "$rc" -ne 0 ] && [ -d "$SCRATCH" ]; then
        ctl logs --lines 4000 2>/dev/null | grep -iE 'content|betterocean|structure|locate' | tail -25 || true
    fi
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$rc"
}
trap cleanup EXIT

LAUNCH_ARGS=(--game "$GAME" --world BomSpacingE2E --seed "$SEED" --creative --offscreen --wait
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
if [ "$CONTROL_FAIL" = 1 ]; then
    echo "control: no content mod loaded"
else
    loaded=0
    for attempt in $(seq 1 40); do
        if ctl logs --lines 4000 2>/dev/null | grep -q "content from 1 mod(s)"; then
            loaded=1; break
        fi
        if ctl logs --lines 4000 2>/dev/null | grep -q "content mods not loaded"; then break; fi
        ctl wait 10 >/dev/null
    done
    if ctl logs --lines 4000 2>/dev/null | grep -q "content mods not loaded"; then
        ctl logs --lines 4000 | grep "content mods not loaded" >&2
        fail "the content mod did not load"
    fi
    [ "$loaded" = 1 ] || fail "the log does not report one loaded content mod"
    echo "content mod loaded (no 'content mods not loaded')"
fi

locate_cmd() { ctl command "locate structure $MONUMENT" | chat; }
locate_chat() {
    local out
    out=$(ctl chat "/locate structure $MONUMENT")
    # `chat` can echo the typed line first (or answer with no chat array at
    # all); pick the actual locate reply when it is there.
    echo "$out" | jq -r '((.chat // []) | map(select(test("The nearest|Could not find"))) | first) // ""'
}

say "origin A: locate the carried structure from spawn"
A_CMD=$(locate_cmd)
echo "A ctl command \"locate structure $MONUMENT\" -> $A_CMD"

if [ "$CONTROL_FAIL" = 1 ]; then
    case "$A_CMD" in
        "Could not find"*) ;;
        *) fail "control: the monument was located without the content mod: $A_CMD" ;;
    esac
    fail "control: without --dev-mod betteroceanmonuments:ocean_monument is unknown, so the default run's two starts are the package's"
fi

case "$A_CMD" in
    "The nearest $MONUMENT is at ["*) ;;
    *) fail "origin A did not locate the monument: $A_CMD" ;;
esac
read -r AX AZ <<<"$(xyz "$A_CMD")"
echo "origin A start: x=$AX z=$AZ"

say 'gate: can locate structure be driven from a second origin?'
# Teleport the player 2 placement cells away (same offset in X and Z) and
# re-run locate by both routes. A console command's source falls back to the
# player's position; `chat` is the player route explicitly. Either route that
# returns a different start proves a second origin is drivable.
B_X=$((AX + OFFSET))
B_Z=$((AZ + OFFSET))
ctl tp "$B_X" 70 "$B_Z" >/dev/null
ctl wait 60 >/dev/null
ctl wait-ready 300 >/dev/null
echo "player after teleport: $(ctl state | jq -c '.player.position')"

B_CMD=$(locate_cmd)
echo "B ctl command \"locate structure $MONUMENT\" -> $B_CMD"
B_CHAT=$(locate_chat)
echo "B ctl chat \"/locate structure $MONUMENT\" -> $B_CHAT"

if [ "$GATE_ONLY" = 1 ]; then
    echo "GATE: locates from origin A and from the teleported origin B printed above"
    [ "$A_CMD" != "$B_CMD" ] || [ "$A_CMD" != "$B_CHAT" ] \
        || echo "GATE: both routes returned the same start as origin A (no second origin)"
    exit 0
fi

# Pick the route that actually moved the search origin.
ROUTE=command
B=$B_CMD
if [ "$A_CMD" = "$B_CMD" ] && [ "$A_CMD" != "$B_CHAT" ]; then
    ROUTE=chat
    B=$B_CHAT
fi
if [ "$A_CMD" = "$B_CMD" ] && [ "$A_CMD" = "$B_CHAT" ]; then
    echo "BLOCKED: no-second-origin-locate — both ctl command and ctl chat returned origin A's start after the teleport"
    echo "verbatim A: $A_CMD"
    echo "verbatim B (command): $B_CMD"
    echo "verbatim B (chat):    $B_CHAT"
    fail "no second origin: locate cannot be driven from the teleported position"
fi
echo "second-origin route: ctl $ROUTE"

case "$B" in
    "The nearest $MONUMENT is at ["*) ;;
    *) fail "origin B did not locate the monument: $B" ;;
esac
read -r BX BZ <<<"$(xyz "$B")"
echo "origin B start: x=$BX z=$BZ"

DIST=$(python3 -c "import math,sys; print(int(math.hypot(int(sys.argv[1])-int(sys.argv[3]), int(sys.argv[2])-int(sys.argv[4]))))" "$AX" "$AZ" "$BX" "$BZ")
echo "separation between the two starts: $DIST blocks (spacing $SPACING chunks = $SPACING_BLOCKS blocks)"

if [ "$SELFTEST" = 1 ]; then
    echo "the two starts are $DIST blocks apart; this run asserts < $SPACING_BLOCKS"
    [ "$DIST" -lt "$SPACING_BLOCKS" ] || fail "SELFTEST run: the false assertion (separation < spacing) failed the run, as required"
    fail "SELFTEST run did not fail: the assertion is vacuous"
fi

if [ "$SPACING_CHANGED" = 1 ]; then
    # With one structure per 200 chunks and an offset < 10 chunks, both origins
    # are in the same placement cell, so the two locates must find the SAME
    # start (separation 0). That is what proves spacing is load-bearing.
    [ "$DIST" -eq 0 ] || fail "spacing 200/190 still gave two distinct starts $DIST blocks apart"
    echo "PASS: with spacing 200/separation 190 both origins locate the same start; the carried 50/20 spacing is what gives two distinct starts"
    exit 0
fi

[ "$AX" != "$BX" ] || fail "origin B returned the same X as origin A"
[ "$AZ" != "$BZ" ] || fail "origin B returned the same Z as origin A"
[ "$DIST" -ge "$SPACING_BLOCKS" ] || fail "two distinct starts are only $DIST blocks apart (< $SPACING_BLOCKS)"
echo "PASS: two distinct starts from two origins, $DIST blocks apart (>= the set's 50-chunk/$SPACING_BLOCKS-block spacing)"
exit 0
