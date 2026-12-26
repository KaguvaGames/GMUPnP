#!/bin/bash
# Builds the test router's daemon, miniupnpd (BSD-3-Clause, the same project as miniupnpc), from its official release
# with the nftables backend, into ~/gmupnp_router. Only for tests (tools/linux/router_sim.sh): it is not part of GMUPnP.
#   build_miniupnpd.sh <miniupnpd-X.Y.Z.tar.gz>
# Needs: gcc, make, libmnl-dev, libnftnl-dev (sudo apt-get install libmnl-dev libnftnl-dev).
set -e
TAR="$1"; DIR="$HOME/gmupnp_router"
[ -f "$TAR" ] || { echo "usage: $0 miniupnpd-X.Y.Z.tar.gz"; exit 2; }
mkdir -p "$DIR/src" "$DIR/nft"
rm -rf "$DIR/src/"*
tar xzf "$TAR" -C "$DIR/src" --strip-components=1
cd "$DIR/src"
{ ./configure --firewall=nftables --leasefile --vendorcfg && make -j2 miniupnpd; } > "$DIR/build.log" 2>&1 || { tail -30 "$DIR/build.log"; exit 1; }
cp miniupnpd "$DIR/miniupnpd"
cp netfilter_nft/scripts/*.sh "$DIR/nft/"
grep -E "ENABLE_PCP|ENABLE_NATPMP|IGD_V2|USE_NFTABLES" config.h | grep -v "^/\*"
"$DIR/miniupnpd" --version 2>&1 | head -2 || true
echo "built $DIR/miniupnpd"
