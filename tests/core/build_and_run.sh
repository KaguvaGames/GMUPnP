#!/bin/bash
# Builds tests/core/core_test on Linux (GMUPnP's native code with GMUPNP_CORE_TEST, miniupnpc, libnatpmp) and runs it
# as the player's device of the pretend router (tools/linux/router_sim.sh), in its three setups. Needs sudo.
#   bash tests/core/build_and_run.sh            (from the repo folder copied to the Linux machine)
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
E="$ROOT/source/GMUPnP_gml/extensions/GMUPnP/source"; TP="$E/third_party"; OUT="${OUT:-/tmp/gmupnp_core}"
SIM="bash $ROOT/tools/linux/router_sim.sh"
mkdir -p "$OUT"; cd "$OUT" || exit 1
DEFS="-DMINIUPNP_STATICLIB -DNATPMP_STATICLIB -DENABLE_STRNATPMPERR -DMINIUPNPC_SET_SOCKET_TIMEOUT -DMINIUPNPC_GET_SRC_ADDR -D_DEFAULT_SOURCE -D_BSD_SOURCE"
for f in "$TP"/miniupnpc/src/*.c; do gcc -c -O1 -w $DEFS -I"$TP/config" -I"$TP/miniupnpc/include" -I"$TP/miniupnpc/src" "$f" -o "mu_$(basename "$f" .c).o" || exit 1; done
gcc -c -O1 -w $DEFS -I"$TP/libnatpmp" "$TP/libnatpmp/natpmp.c" -o natpmp.o || exit 1
g++ -std=c++17 -O1 -g -Wall -Wextra -DGMUPNP_CORE_TEST $DEFS -I"$E/src" -I"$E/src/native" -I"$E/code_gen" -I"$E/code_gen/core" \
  -I"$TP/miniupnpc/include" -I"$TP/libnatpmp" "$E"/src/native/*.cpp "$E"/code_gen/core/*.cpp "$E"/code_gen/native/*.cpp \
  "$ROOT/tests/core/core_test.cpp" ./*.o -lpthread -o core_test 2>&1 | grep -E "error|warning" | head -40
[ -x core_test ] || { echo "BUILD FAILED"; exit 1; }
RC=0
for mode in full cgnat norouter; do
  case $mode in
    full) $SIM up public >/dev/null ;;
    cgnat) $SIM up cgnat >/dev/null ;;
    norouter) $SIM up public >/dev/null; $SIM stop >/dev/null ;;
  esac
  echo "################ $mode"
  $SIM exec "$OUT/core_test" $mode || RC=1
done
$SIM down >/dev/null
echo "core tests exit $RC"
exit $RC
