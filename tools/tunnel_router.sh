#!/bin/bash
# The simulated router of the Ubuntu VM, made reachable from the other test machines through SSH tunnels (run on the
# laptop). The game there then uses igd_url=http://127.0.0.1:15000/rootDesc.xml (Android emulator: 10.0.2.2:15000),
# router_types=Igd and internal_client=10.77.0.2: only HTTP to the simulated router, no search on the real network, so
# the real home router is never contacted.
#     bash tools/tunnel_router.sh up [machine...]     (default: windowspc macmini)
#     bash tools/tunnel_router.sh ports               the router's forwarded ports (its firewall rules)
#     bash tools/tunnel_router.sh down
# MAC_SSH: extra ssh options for the Mac (for example -o HostName=<its address>).
cd "$(dirname "$0")/.." || exit 1
PIDS=/tmp/gmupnp_tunnels.pids
case "$1" in
up)
    shift; M=("${@:-windowspc macmini}"); M=(${M[*]})
    scp -q tools/linux/router_sim.sh ubuntuvm:gmupnp_router/ 2>/dev/null
    ssh ubuntuvm 'bash ~/gmupnp_router/router_sim.sh down >/dev/null 2>&1; bash ~/gmupnp_router/router_sim.sh up public' 2>/dev/null || exit 1
    ssh -N -o ExitOnForwardFailure=yes -L 15000:10.77.0.1:5000 ubuntuvm 2>/dev/null & echo $! > $PIDS
    for m in "${M[@]}"; do
        o=""; [ "$m" = macmini ] && o="${MAC_SSH:-}"
        ssh -N $o -o ExitOnForwardFailure=yes -R 15000:127.0.0.1:15000 "$m" 2>/dev/null & echo $! >> $PIDS
    done
    sleep 4
    curl -s -m 5 http://127.0.0.1:15000/rootDesc.xml | grep -o "<friendlyName>[^<]*" | head -1
    ;;
ports)
    ssh ubuntuvm 'sudo -n ip netns exec gmu_rtr nft list ruleset | grep -E "dport [0-9]+ .*dnat" || echo "no forwarded ports"' 2>/dev/null
    ;;
down)
    [ -f $PIDS ] && kill $(cat $PIDS) 2>/dev/null; rm -f $PIDS
    ssh ubuntuvm 'bash ~/gmupnp_router/router_sim.sh down' 2>/dev/null
    ;;
*) echo "usage: tunnel_router.sh up|ports|down"; exit 2 ;;
esac
