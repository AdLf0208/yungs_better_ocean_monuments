#!/usr/bin/env bash
# Drive all four spacing-leg modes, each in its own blocking build-slot lease.
# CTL/GAME/RES must name the exact-pin control client and pin-matched 26.3 root.
set -u
CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
EVID=$CLONE/ports/_shared/evidence/betteroceanmonuments-e2e
SCRIPT=$CLONE/ports/betteroceanmonuments/tools/spacing-e2e.sh
mkdir -p "$EVID"

leg() { # <tag> <mode-var-assignment...>
    local tag=$1; shift
    echo "== leg $tag =="
    env CTL="$CTL" GAME="$GAME" RES="$RES" "$@" \
        ports/tools/build-slot.sh run --job "bom-spacing-$tag" \
            --port ports/betteroceanmonuments --step e2e -- "$SCRIPT" \
        > "$EVID/e2e-spacing-$tag.log" 2>&1
    local rc=$?
    echo "LEG:$tag EXIT:$rc"
    grep -E '^(A ctl|B ctl|origin [AB] start|separation|second-origin route|PASS:|FAIL:|BLOCKED:|CONTROL|with spacing|the two starts|the natural|EXIT:)' \
        "$EVID/e2e-spacing-$tag.log" | tail -20
}

leg default
leg control CONTROL_FAIL=1
leg spacing-changed SPACING_CHANGED=1
leg selftest SELFTEST=1
