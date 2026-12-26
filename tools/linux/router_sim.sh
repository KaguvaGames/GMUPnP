#!/bin/bash
# A pretend home router for GMUPnP's tests, made of Linux network namespaces. Nothing touches the machine's real network
# and no real router is ever asked for anything.
#
#   gmu_lan  the player's device   10.77.0.10/24, default route through the router
#   gmu_rtr  the router            LAN 10.77.0.1/24 (bridge), WAN $WAN_IP; runs miniupnpd (UPnP IGD + PCP + NAT-PMP)
#   gmu_wan  "the internet"        the other end of the WAN cable
#   host     10.77.0.2/24 on the router's LAN (no default route change), so SSH tunnels from other test machines can
#            reach the router's UPnP port (http://10.77.0.1:5000/rootDesc.xml)
#
# Usage (needs sudo):
#   router_sim.sh up [public|cgnat]   build it and start miniupnpd (cgnat: the WAN address is 100.64.12.34, double NAT)
#   router_sim.sh down                remove everything
#   router_sim.sh stop | start        stop / start only miniupnpd (to test "no router")
#   router_sim.sh rules               the port forwards miniupnpd has made (nft)
#   router_sim.sh exec <cmd...>       run a command as the player's device (inside gmu_lan, as the calling user)
# MINIUPNPD=<path of the miniupnpd binary> (default ~/gmupnp_router/miniupnpd, built by build_miniupnpd.sh)
set -u
DIR="$HOME/gmupnp_router"
MINIUPNPD="${MINIUPNPD:-$DIR/miniupnpd}"
NFT_SCRIPTS="${NFT_SCRIPTS:-$DIR/nft}"
S="sudo -n"

wan_for() { [ "${1:-public}" = cgnat ] && echo "100.64.12.34/10 100.64.0.1" || echo "11.22.33.44/24 11.22.33.1"; }

conf() {
  local ext_ip=$1
  cat <<EOF
ext_ifname=r_wan
listening_ip=br0
http_port=5000
enable_upnp=yes
enable_pcp_pmp=yes
ext_allow_private_ipv4=yes
secure_mode=no
system_uptime=yes
friendly_name=GMUPnP Test Router
model_name=miniupnpd test
notify_interval=60
min_lifetime=2
max_lifetime=86400
uuid=4e8b5d2e-2a0e-4f5b-9a1c-6d0c0a7e0001
lease_file=$DIR/leases
allow 1-65535 10.77.0.0/24 1-65535
deny 0-65535 0.0.0.0/0 0-65535
EOF
}

up() {
  down >/dev/null 2>&1
  read -r WAN_CIDR WAN_GW <<<"$(wan_for "${1:-public}")"
  $S ip netns add gmu_lan && $S ip netns add gmu_rtr && $S ip netns add gmu_wan || exit 1
  # router: a bridge for the LAN, two cables on it (player's device, host)
  $S ip -n gmu_rtr link add br0 type bridge
  $S ip link add r_lan1 netns gmu_rtr type veth peer name eth0 netns gmu_lan
  $S ip link add r_lan2 netns gmu_rtr type veth peer name h_gmu
  $S ip link add r_wan netns gmu_rtr type veth peer name w_wan netns gmu_wan
  $S ip -n gmu_rtr link set r_lan1 master br0
  $S ip -n gmu_rtr link set r_lan2 master br0
  $S ip -n gmu_rtr addr add 10.77.0.1/24 dev br0
  $S ip -n gmu_rtr addr add "$WAN_CIDR" dev r_wan
  for l in lo br0 r_lan1 r_lan2 r_wan; do $S ip -n gmu_rtr link set $l up; done
  $S ip -n gmu_rtr route add default via "$WAN_GW"
  $S ip netns exec gmu_rtr sysctl -qw net.ipv4.ip_forward=1
  # the player's device
  $S ip -n gmu_lan addr add 10.77.0.10/24 dev eth0
  $S ip -n gmu_lan link set lo up; $S ip -n gmu_lan link set eth0 up
  $S ip -n gmu_lan route add default via 10.77.0.1
  # multicast for the SSDP search leaves through the default route's interface
  # "the internet"
  $S ip -n gmu_wan addr add "${WAN_GW}/${WAN_CIDR#*/}" dev w_wan
  $S ip -n gmu_wan link set lo up; $S ip -n gmu_wan link set w_wan up
  # the host on the LAN (connected route only)
  $S ip addr add 10.77.0.2/24 dev h_gmu; $S ip link set h_gmu up
  # nftables chains for miniupnpd, inside the router only
  $S ip netns exec gmu_rtr sh "$NFT_SCRIPTS/nft_init.sh" >/dev/null || { echo "nft_init failed"; exit 1; }
  # like a home router: the LAN may go out, answers come back in; from outside only what miniupnpd forwards
  $S ip netns exec gmu_rtr nft insert rule inet filter forward ct state established,related accept
  $S ip netns exec gmu_rtr nft add rule inet filter forward iifname br0 accept
  conf "${WAN_CIDR%/*}" > "$DIR/miniupnpd.conf"
  start
  echo "router up: WAN ${WAN_CIDR%/*}, LAN 10.77.0.1, device 10.77.0.10"
}

start() {
  $S ip netns exec gmu_rtr "$MINIUPNPD" -f "$DIR/miniupnpd.conf" -P "$DIR/miniupnpd.pid" -d > "$DIR/miniupnpd.log" 2>&1 &
  for i in $(seq 1 50); do
    $S ip netns exec gmu_rtr ss -ltn 2>/dev/null | grep -q ':5000 ' && { echo "miniupnpd running"; return 0; }
    sleep 0.1
  done
  echo "miniupnpd did not start:"; tail -20 "$DIR/miniupnpd.log"; return 1
}

stop() {
  $S ip netns pids gmu_rtr 2>/dev/null | xargs -r $S kill 2>/dev/null
  sleep 0.3
  $S ip netns pids gmu_rtr 2>/dev/null | xargs -r $S kill -9 2>/dev/null
  echo "miniupnpd stopped"
}

down() {
  stop
  $S ip link del h_gmu 2>/dev/null
  for n in gmu_lan gmu_rtr gmu_wan; do $S ip netns del $n 2>/dev/null; done
  rm -f "$DIR/leases" "$DIR/miniupnpd.pid"
  echo "router down"
}

case "${1:-}" in
  up) up "${2:-public}" ;;
  down) down ;;
  start) start ;;
  stop) stop ;;
  rules) $S ip netns exec gmu_rtr nft list ruleset | grep -E "dnat|redirect|udp|tcp" ;;
  exec) shift; exec $S ip netns exec gmu_lan sudo -n -u "$(id -un)" -E env "PATH=$PATH" "$@" ;;
  *) sed -n '2,20p' "$0"; exit 2 ;;
esac
