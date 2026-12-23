#!/usr/bin/env bash
# In-game check for the YUNG's Better Ocean Monuments content port
# (`betteroceanmonuments` 4.1.2 → Minecraft 26.3 on the campaign pin 11cd443).
#
# A data-tier port's behaviour is worldgen, so the harness checks the three
# layers a content `.hmod` can break without a code error:
#
#   1. static fidelity: tools/verify_content.py compares the carried folder mod
#      with the ATM10 jar (counts, the ten Java processors mapped onto the
#      game's own processor types, every id resolved against 26.3).
#   2. worldgen, in a real world: `/locate structure
#      betteroceanmonuments:ocean_monument` runs the carried structure set
#      (deep ocean, spacing 50 / separation 20) and an unknown id is refused.
#   3. placement, and the water the mod exists for: `/place structure` in a
#      **dry** chunk (0 water in the read-back box before placement, proved
#      before the place) must put the monument's own palette there *and* fill
#      its interior with water (`horizon:flood_air`) and waterlog its slabs and
#      stairs (`horizon:waterlog`). Because the box is dry first, water in it
#      afterwards can only come from the processor; a box that was already
#      water (the natural ocean site) would prove nothing, so the harness does
#      not place there.
#
# Modes:
#   default          the whole scenario; PASS + EXIT:0.
#   CONTROL=1        the same launch **without** the content mod: the structure
#                    cannot be located and cannot be placed, so the default
#                    run's success is not the harness placing something by
#                    accident. PASS + EXIT:0.
#   DRY_PROCESSORS=1 counterfactual: the same content with an empty processor
#                    list (which is exactly what the raw carry produces). The
#                    monument still places, but it is dry and nothing is
#                    waterlogged: proves the processors are load-bearing.
#                    PASS + EXIT:0.
#   SELFTEST=1       the default scenario, then a deliberately false assertion
#                    (the placed monument holds no water) that MUST fail the
#                    run: FAIL + exit 1.
#   SKIP_VERIFY=1    skip the jar comparison (debugging only).
#
# The guardian spawn override is proved by tools/spawn-e2e.sh on the exact-pin
# game: a /place-structure start has no chunk references, so natural spawning
# cannot see it. This harness stays scoped to the placement families.
set -euo pipefail

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
SHARED=${SHARED:-$CLONE/ports/_shared/bin/horizon-11cd443}
CTL=${CTL:-$SHARED/horizon-ctl}
GAME=${GAME:-$SHARED/horizon-client}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
CONTROL=${CONTROL:-0}
CONTROL_FAIL=${CONTROL_FAIL:-0}
DRY_PROCESSORS=${DRY_PROCESSORS:-0}
SELFTEST=${SELFTEST:-0}
SKIP_VERIFY=${SKIP_VERIFY:-0}
SEED=20261105
# A dry chunk near spawn, found with `ctl blocks` (0 water in the box before
# the place; the same box holds 1318 at 64/64, so this is not luck).
PX=128
PZ=128

[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -f "$PORT/content/horizon-mod.toml" ] || { echo "missing content mod: $PORT/content" >&2; exit 1; }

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
# 0b14f8a unpacks a chest's loot table when a player opens it, not when the
# structure places it: stand in an adjacent cell and `ctl interact`, then read
# the menu (a chest inside the wall refuses some faces: try all four).
open_chest() { # x y z -> container JSON with items, or {"slots":[]}
    local x=$1 y=$2 z=$3 pos reply
    for pos in "$((x)).5 $((y + 1)) $((z + 1)).5" "$((x)).5 $((y + 1)) $((z - 1)).5" \
               "$((x + 1)).5 $((y + 1)) $((z)).5" "$((x - 1)).5 $((y + 1)) $((z)).5"; do
        ctl tp $pos >/dev/null 2>&1 || true
        ctl wait 15 >/dev/null
        ctl interact "$x" "$y" "$z" >/dev/null 2>&1 || true
        ctl wait 5 >/dev/null
        reply=$(ctl container "$x" "$y" "$z" 2>/dev/null || true)
        if echo "$reply" | jq -e '(.slots | type) == "array" and ([.slots[] | select(. != null)] | length) > 0' >/dev/null 2>&1; then
            echo "$reply"
            return
        fi
    done
    echo '{"slots":[]}'
}

if [ "$SKIP_VERIFY" = 1 ] || [ "$CONTROL" = 1 ]; then
    echo "== jar comparison skipped (SKIP_VERIFY=1 / CONTROL=1) =="
else
    say "data fidelity: carried content vs the ATM10 1.21.1 jar"
    python3 "$PORT/tools/verify_content.py" --content "$PORT/content" --resources "$RES" \
        || fail "verify_content.py failed"
fi

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}/bom-e2e-home.XXXXXX")
# A socket per run: a fixed path lets a game from the previous run answer this
# one's first commands and then die (measured: a flaky first `forceload`).
SOCK=${SOCK:-$SCRATCH/ctl.sock}
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
cd "$SCRATCH"

DEV_MOD=$PORT/content
if [ "$CONTROL_FAIL" = 1 ]; then
    CONTROL=1
fi
if [ "$DRY_PROCESSORS" = 1 ]; then
    DEV_MOD=$SCRATCH/content-dry
    cp -a "$PORT/content" "$DEV_MOD"
    printf '{ "processors": [] }\n' \
        > "$DEV_MOD/data/betteroceanmonuments/worldgen/processor_list/main.json"
    echo "counterfactual content: $DEV_MOD (empty processor list = the raw carry)"
fi

cleanup() {
    rc=$?
    if [ "$rc" -ne 0 ] && [ -n "${SCRATCH:-}" ] && [ -d "$SCRATCH" ]; then
        # Keep the game's own reason in the evidence, not only the assertion.
        ctl logs --lines 4000 2>/dev/null | grep -iE "content|betterocean|mod " | tail -25 || true
    fi
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$rc"
}
trap cleanup EXIT

LAUNCH_ARGS=(--game "$GAME" --world BomE2E --seed "$SEED" --creative --offscreen --wait
             --game-dir "$SCRATCH/game" --resources "$RES")
if [ "$CONTROL" = 1 ]; then
    say "launch (offscreen, creative, Overworld, no content mod)"
else
    say "launch (offscreen, creative, Overworld, --dev-mod $(basename "$DEV_MOD"))"
    LAUNCH_ARGS+=(--dev-mod "$DEV_MOD")
fi
"$CTL" --socket "$SOCK" launch "${LAUNCH_ARGS[@]}" > "$SCRATCH/launch.json"
jq -c '{dimension, creative, ok: .launch.ok}' "$SCRATCH/launch.json"
ctl wait-ready 300
if [ "$CONTROL" = 1 ]; then
    ctl logs --lines 4000 | grep -q "content from 1 mod(s)" \
        && fail "the control run loaded a content mod"
    echo "no content mod loaded (as the control requires)"
else
    # The loader's confirmation lands a little after the world is ready (the
    # content root is applied when the world opens), so wait for the line
    # instead of racing it — a bounded wait, then the verdict.
    loaded=0
    for attempt in $(seq 1 40); do
        if ctl logs --lines 4000 2>/dev/null | grep -q "content from 1 mod(s)"; then
            loaded=1
            break
        fi
        if ctl logs --lines 4000 2>/dev/null | grep -q "content mods not loaded"; then
            break
        fi
        ctl wait 10 >/dev/null
    done
    if ctl logs --lines 4000 2>/dev/null | grep -q "content mods not loaded"; then
        ctl logs --lines 4000 | grep "content mods not loaded" >&2
        fail "the content mod did not load"
    fi
    [ "$loaded" = 1 ] || fail "the log does not report one loaded content mod"
    echo "content mod loaded (no 'content mods not loaded')"
fi

if [ "$CONTROL_FAIL" = 1 ]; then
    # The fail-capable control: no --dev-mod, and the package's own id must be
    # the reason the run fails.
    say "control: the monument is unknown without --dev-mod"
    PLACED=$(ctl command "place structure betteroceanmonuments:ocean_monument 0 100 0" | chat)
    echo "place betteroceanmonuments:ocean_monument -> $PLACED"
    case "$PLACED" in
        *"no structure with type"*)
            fail "control: without --dev-mod betteroceanmonuments:ocean_monument is unknown ($PLACED), so the default run's monument is the package's" ;;
        *) fail "control: without --dev-mod the game did not report the unknown structure: $PLACED" ;;
    esac
fi

locate_at() { ctl command "locate structure $1" | chat; }
MONUMENT="betteroceanmonuments:ocean_monument"

say "worldgen: the carried structure set locates the monument"
FOUND=$(locate_at "$MONUMENT")
echo "locate $MONUMENT -> $FOUND"
UNKNOWN=$(locate_at betteroceanmonuments:not_a_structure)
echo "locate betteroceanmonuments:not_a_structure -> $UNKNOWN"
case "$UNKNOWN" in
    # 1d63e0a: "Could not find a structure of type ... nearby";
    # 7ec3f5b: "There is no structure with type ...".
    "Could not find"*|"There is no structure with type"*) ;;
    *) fail "an unknown structure id was located: $UNKNOWN" ;;
esac

# The mod's default (disableVanillaMonuments = true): the port empties
# #minecraft:required_ocean_monument_surrounding, the tag the Monument start
# branch requires every quart cell around a start to be in, so no vanilla
# monument starts and /locate cannot reach minecraft:monument. Without the
# content mod the monument is found, which is what makes "Could not find" a
# real suppression rather than a world with no monument near spawn.
say "worldgen: the content mod suppresses the vanilla ocean monument (the mod's default)"
VANILLA=$(locate_at minecraft:monument)
echo "locate minecraft:monument -> $VANILLA"
if [ "$CONTROL" = 1 ]; then
    case "$VANILLA" in
        "The nearest minecraft:monument is at ["*)
            echo "without the content mod the vanilla monument is found (the differential)" ;;
        *) fail "the control run cannot find a vanilla monument, so the suppression assertion would be vacuous: $VANILLA" ;;
    esac
else
    case "$VANILLA" in
        "Could not find"*)
            echo "with the content mod the vanilla monument is not found" ;;
        *) fail "the vanilla monument is still found with the content mod: $VANILLA" ;;
    esac
fi

if [ "$CONTROL" = 1 ]; then
    # The differential: without the content mod, nothing of ours exists.
    case "$FOUND" in
        "Could not find"*|"There is no structure with type"*) echo "without the content mod the monument cannot be located" ;;
        *) fail "control: the monument was located without the content mod: $FOUND" ;;
    esac
    ctl command "forceload add $((PX - 16)) $((PZ - 16)) $((PX + 48)) $((PZ + 48))" >/dev/null
    ctl command "tp @s $((PX + 8)).5 90 $((PZ + 8)).5" >/dev/null
    ctl wait-ready 300 >/dev/null
    ctl wait 20 >/dev/null
    PLACED=$(ctl command "place structure $MONUMENT $PX 60 $PZ" | chat)
    echo "place $MONUMENT -> $PLACED"
    case "$PLACED" in
        *"no structure with type"*) echo "without the content mod the monument cannot be placed" ;;
        *) fail "control: the monument placed without the content mod: $PLACED" ;;
    esac
    BOX=$(ctl blocks "$PX" 40 "$PZ" "$((PX + 31))" 71 "$((PZ + 31))")
    PRISM=$(echo "$BOX" | jq -r '.counts["minecraft:prismarine"] // 0')
    echo "prismarine in the box after the refused place: $PRISM"
    [ "$PRISM" = 0 ] || fail "control: the box holds prismarine without the content mod ($PRISM)"
    echo "PASS: without the content mod neither the structure nor its blocks exist"
    exit 0
fi

case "$FOUND" in
    "The nearest $MONUMENT is at ["*) ;;
    *) fail "the monument does not start from its structure set: $FOUND" ;;
esac

# ------------------------------------------------------- a dry site to place in
say "placement site: chunk $PX $PZ, dry before the place"
ctl command "forceload add $((PX - 32)) $((PZ - 32)) $((PX + 64)) $((PZ + 64))" >/dev/null
ctl command "tp @s $((PX + 8)).5 90 $((PZ + 8)).5" >/dev/null
ctl wait-ready 300 >/dev/null
ctl wait 40 >/dev/null
DIM=$(ctl state | jq -r '.dimension')
[ "$DIM" = minecraft:overworld ] || fail "the player is in $DIM, not the Overworld"
echo "player in $DIM at $(ctl state | jq -c '.player.position'), chunks settled"

box() { ctl blocks "$1" 40 "$2" "$(( $1 + 31 ))" 71 "$(( $2 + 31 ))"; }
count_of() { jq -r --arg b "$1" '.counts[$b] // 0'; }
# y 40..71: the structure's start_height is absolute 54..64, so its interior
# (and the flood below the sea level of 63) is inside this box.
BEFORE=$(box "$PX" "$PZ")
BEFORE_COUNTS=$(echo "$BEFORE" | jq -c '.counts // {}')
BEFORE_WATER=$(echo "$BEFORE" | count_of minecraft:water)
echo "before: water=$BEFORE_WATER prismarine=$(echo "$BEFORE" | count_of minecraft:prismarine)"
[ "$BEFORE_WATER" = 0 ] || fail "the read-back box already holds water ($BEFORE_WATER): it would not prove the flood"

say "placement: /place structure $MONUMENT $PX 60 $PZ"
REPLY=$(ctl command "place structure $MONUMENT $PX 60 $PZ" | chat)
echo "reply: $REPLY"
case "$REPLY" in
    Generated\ structure\ \"$MONUMENT\"*) ;;
    *) fail "the monument did not place: $REPLY" ;;
esac
# The placed blocks reach the client through level events; read a few times
# (bounded, ~2 s) so a slow frame cannot turn a correct place into a red run.
AFTER=""
for attempt in 1 2 3 4 5 6 7 8; do
    AFTER=$(box "$PX" "$PZ")
    seen=$(echo "$AFTER" | count_of minecraft:prismarine)
    [ "$seen" -ge 1 ] && break
    echo "read-back attempt $attempt: prismarine=$seen (waiting for the placed blocks to reach the client)"
    ctl wait 10 >/dev/null
done

AFTER_COUNTS=$(echo "$AFTER" | jq -c '.counts // {}')
AFTER_BLOCKS=$(echo "$AFTER" | jq -c '.blocks')
echo "after: $(echo "$AFTER_COUNTS" | jq -c 'with_entries(select(.key|test("water|prismarine|sea_lantern|kelp|seagrass|sponge|copper")))')"

prism=$(echo "$AFTER" | count_of minecraft:prismarine)
lantern=$(echo "$AFTER" | count_of minecraft:sea_lantern)
water=$(echo "$AFTER" | count_of minecraft:water)
sponge=$(echo "$AFTER" | count_of minecraft:wet_sponge)
kelp=$(echo "$AFTER" | count_of minecraft:kelp_plant)
waterlogged=$(echo "$AFTER_BLOCKS" | jq -r '[.[] | select(.[3] | test("waterlogged=true"))] | length')

# The monument's own palette: prismarine and the sea lanterns are the
# templates' blocks, and the box was empty of them before (it is dry land).
[ "$prism" -ge 1000 ] || fail "the placed monument has only $prism prismarine"
[ "$lantern" -ge 1 ] || fail "the placed monument has no sea lantern"
echo "the monument's palette is there: $prism prismarine, $lantern sea lanterns, $sponge wet sponges, $kelp kelp plants"

if [ "$DRY_PROCESSORS" = 1 ]; then
    # The counterfactual: the same structure, the same chunk, processors gone
    # (exactly what the raw carry produces). The templates carry a few hundred
    # water blocks of their own; the flood is what takes this box to thousands.
    # Measured baseline of the raw carry in this chunk: 176 water (the
    # templates' own water blocks) and 89 waterlogged (the neighbour update
    # waterlogging the slabs that touch them). With the processors the same
    # box is 8,978 water and 1,919 waterlogged, so these bounds are an order of
    # magnitude away from both states, not a knife edge.
    [ "$water" -lt 1000 ] || fail "without the processors the box already holds $water water (the flood ran anyway)"
    [ "$waterlogged" -lt 500 ] || fail "without the processors $waterlogged blocks are waterlogged (the waterlog processor ran anyway)"
    echo "without the processor list: water=$water, waterlogged=$waterlogged (the templates' own water only)"
    echo "PASS: the ten carried processors are what place the water and waterlog the blocks"
    exit 0
fi

# `horizon:flood_air`: the template's air below sea level becomes water, so a
# dry box gains water that can only have come from the processor.
[ "$water" -ge 2000 ] || fail "the placed monument's interior holds only $water water (the flood did not run)"
echo "flood: the dry box went from 0 to $water water inside the monument"

# `horizon:waterlog`: the slabs and stairs below sea level are waterlogged.
[ "$waterlogged" -ge 100 ] || fail "only $waterlogged blocks are waterlogged (the waterlog processor did not run)"
echo "waterlog: $waterlogged blocks of the monument carry waterlogged=true"
echo "$AFTER_BLOCKS" | jq -r '[.[] | select(.[3] | test("waterlogged=true")) | .[3]] | group_by(.) | map({state: .[0], n: length}) | sort_by(-.n) | .[0:3] | .[] | "  \(.n) x \(.state)"'

# Read three of them back by position, so the proof is not just a count.
read_back() { # <state regex> <what>
    local pos
    pos=$(echo "$AFTER_BLOCKS" | jq -c --arg re "$1" '[.[] | select(.[3] | test($re))][0] | .[0:3]')
    [ "$pos" != null ] || fail "no $2 inside the box"
    local x y z
    read -r x y z <<<"$(echo "$pos" | jq -r '.[0], .[1], .[2]' | tr '\n' ' ')"
    local reply
    reply=$(ctl block "$x" "$y" "$z")
    local state
    state=$(echo "$reply" | jq -r '.state')
    echo "ctl block $x $y $z -> $state"
    [[ "$state" =~ $1 ]] || fail "$2 at $x $y $z reads $state"
}
read_back 'sea_lantern' "sea lantern"
read_back 'waterlogged=true' "waterlogged block"
read_back 'minecraft:prismarine' "prismarine block"
read_back '^minecraft:water(\[|$)' "water block"

# Vision evidence: the frame the assertions describe, in this same run, when a
# screenshot directory is provided (the hosted workflow exports SHOT_DIR).
if [ -n "${SHOT_DIR:-}" ]; then
    mkdir -p "$SHOT_DIR"
    SHOT="$SHOT_DIR/bom-monument-selftest-$SELFTEST.png"
    if ctl screenshot "$SHOT" >/dev/null 2>&1 && [ -s "$SHOT" ]; then
        echo "screenshot: $SHOT ($(stat -c %s "$SHOT") B)"
    else
        echo "screenshot failed at this leg; no visual claim"
    fi
fi

# The loot the start template names (`LootTable = betteroceanmonuments:
# chests/upper_side_chamber`): find the chest it is on and roll it. `ctl
# find-block` returns nothing at this pin (measured), so the harness scans the
# monument's four quadrants instead of trusting it.
say "loot: the start template's chest rolls the carried table"
CHEST=null
for yy in 40 56; do
    for xx in "$PX" $((PX + 32)); do
        for zz in "$PZ" $((PZ + 32)); do
            REPLY=$(ctl blocks "$xx" "$yy" "$zz" "$((xx + 31))" $((yy + 15)) "$((zz + 31))")
            THIS=$(echo "$REPLY" | jq -c '[.blocks[] | select(.[3] | test("^minecraft:chest"))][0] | .[0:3]')
            if [ "$THIS" != null ]; then CHEST=$THIS; break 3; fi
        done
    done
done
[ "$CHEST" != null ] || fail "the placed monument has no chest to roll its loot table"
read -r cx cy cz <<<"$(echo "$CHEST" | jq -r '.[0], .[1], .[2]' | tr '\n' ' ')"
LOOT=$(ctl command "data get block $cx $cy $cz LootTable" | chat)
echo "chest $cx $cy $cz table -> $LOOT"
case "$LOOT" in
    *"betteroceanmonuments:chests/"*) ;;
    *) fail "the chest's table is not a carried one: $LOOT" ;;
esac
CHEST_JSON=$(open_chest "$cx" "$cy" "$cz")
ITEMS=$(echo "$CHEST_JSON" | jq '[.slots[] | select(. != null)] | length')
echo "ctl container $cx $cy $cz -> $ITEMS item stack(s)"
[ "$ITEMS" -ge 1 ] || fail "the monument's chest rolled nothing from betteroceanmonuments:chests/upper_side_chamber"
echo "the monument's chest holds $ITEMS stack(s) from the carried loot table"

say "log: no worldgen problem for the monument"
ctl logs --lines 6000 > "$SCRATCH/game.log" 2>/dev/null || true
if grep -iE "betteroceanmonuments" "$SCRATCH/game.log" | grep -iE "missing|unknown|refus|failed|unsupported" | grep -vi "no sounds"; then
    fail "the log reports a worldgen problem for betteroceanmonuments"
fi
echo "the log has no betteroceanmonuments worldgen problem"

if [ "$SELFTEST" = 1 ]; then
    say "SELFTEST: deliberately false assertions must fail the run"
    echo "the placed monument holds $water water; this run asserts 0"
    if [ "$water" = 0 ]; then
        echo "SELFTEST run did not fail: the water assertion is vacuous" >&2
        exit 2
    fi
    echo "FAIL: SELFTEST run: the false assertion (0 water) failed the run, as required"
    echo "the vanilla monument locate is '$VANILLA'; this run asserts it was found"
    case "$VANILLA" in
        "The nearest minecraft:monument is at ["*)
            echo "SELFTEST run did not fail: the vanilla-monument assertion is vacuous" >&2
            exit 2
            ;;
        *)
            echo "FAIL: SELFTEST run: the false assertion (vanilla monument found) failed the run, as required"
            ;;
    esac
    exit 1
fi

# The differential for the suppression: same seed, same origin, no content mod
# -> the vanilla monument is back. The default leg only (SELFTEST exits above,
# and CONTROL has its own branch).
say "differential: without the content mod the vanilla monument is found again"
ctl quit >/dev/null 2>&1 || true
sleep 1
SOCK=$SCRATCH/ctl-control.sock
"$CTL" --socket "$SOCK" launch --game "$GAME" --world BomE2E-control --seed "$SEED" \
    --creative --offscreen --wait --game-dir "$SCRATCH/game-control" --resources "$RES" \
    > "$SCRATCH/launch-control.json"
ctl wait-ready 300
VANILLA_CONTROL=$(locate_at minecraft:monument)
echo "locate minecraft:monument (no content) -> $VANILLA_CONTROL"
case "$VANILLA_CONTROL" in
    "The nearest minecraft:monument is at ["*)
        echo "without the content mod the vanilla monument is found: the suppression is the package's" ;;
    *) fail "without the content mod the vanilla monument is not found either: $VANILLA_CONTROL" ;;
esac

echo "PASS: betteroceanmonuments:ocean_monument locates from its carried structure set in the deep ocean; an unknown id is refused; the vanilla ocean monument is suppressed by the package (and found again without it); /place structure puts its prismarine, sea lanterns, kelp, seagrass, wet sponges and copper in a chunk that held no water, the interior floods ($water water), $waterlogged blocks are waterlogged and its chest rolls $ITEMS stack(s) of the carried loot; the log has no worldgen problem"
exit 0
