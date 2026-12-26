#!/bin/bash
# Compiles the demo for Linux on the Windows PC (no Linux GameMaker needed) and runs its autotest in the Ubuntu machine's
# desktop with its `lxrun` helper. Build libGMUPnP.so first (tools/linux/build_so.sh) and copy it into the extension.
#     bash tools/linux/run_linux.sh [output folder]
# ROUTER=public (or cgnat): runs it instead inside the simulated home network of router_sim.sh (namespace gmu_lan, the
# router miniupnpd at 10.77.0.1) in mode=router, watches the router's firewall for the port the test leaves open, and
# checks that the game's final function closed it when the game ended. ROUTER=fake: mode=fake (the router inside the app)
# in a namespace with only loopback, under strace, listing every address the game talks to. SHOTS=1 with ROUTER: the demo instead, which
# presses its own buttons and saves gmupnp_shot.png for the README. Needs ~/gmupnp_router on the VM
# (tools/linux/build_miniupnpd.sh).
cd "$(dirname "$0")/../.." || exit 1
OUT="${1:-_work/linux}"; rm -rf "$OUT"; mkdir -p "$OUT"; W='C:\gmx\gmupnp\lin'
ssh windowspc "(if exist $W rmdir /s /q $W) & mkdir $W\\src $W\\tools" >/dev/null 2>&1
tar cf - -C source --exclude=out --exclude=third_party --exclude=src --exclude=code_gen --exclude='*.zip' --exclude='*.dll' --exclude='*.dylib' GMUPnP_gml \
  | ssh windowspc "cd /d $W\\src && tar xmf -" 2>/dev/null
# the runtime's Linux runner, from this machine's runtime when the PC's has no Linux module
LR=$(ls /c/ProgramData/GameMakerStudio2/Cache/runtimes/runtime-2024.14.4.268/linux/runner.zip 2>/dev/null)
[ -n "$LR" ] && scp -q "$LR" "windowspc:C:/gmx/gmupnp/linux_runner.zip" 2>/dev/null
scp -q tools/linux/compile_on_pc.sh "windowspc:C:/gmx/gmupnp/lin/tools/" 2>/dev/null
ssh windowspc '"C:\Program Files\Git\bin\bash.exe" /c/gmx/gmupnp/lin/tools/compile_on_pc.sh' 2>/dev/null | tee "$OUT/compile.txt"
grep -q "^compiled" "$OUT/compile.txt" || { echo "COMPILE FAILED"; exit 1; }
ssh windowspc "type $W\\lx.tar" 2>/dev/null | ssh ubuntuvm 'rm -rf ~/run/gmupnp; mkdir -p ~/run/gmupnp && tar xf - -C ~/run/gmupnp && chmod +x ~/run/gmupnp/GMUPnP && echo GMUPnP > ~/run/gmupnp/.program' 2>/dev/null
if [ -z "${ROUTER:-}" ]; then
    ssh ubuntuvm 'LXRUN_TIMEOUT=600 lxrun gmupnp GMUPNP_AUTOTEST=1 </dev/null' > "$OUT/linux.txt" 2>/dev/null
elif [ "$ROUTER" = fake ]; then
    # mode=fake (the phones' test) in a namespace that has only loopback, under strace: lists every address the game
    # sent to or connected to, which must all be 127.0.0.1 (or the X display's local socket)
    ssh ubuntuvm "bash -s" > "$OUT/linux.txt" 2>&1 <<'VM'
U=$(id -un); UID_=$(id -u); rm -rf ~/.config/GMUPnP
sudo -n ip netns del gmu_iso 2>/dev/null; sudo -n ip netns add gmu_iso && sudo -n ip netns exec gmu_iso ip link set lo up
echo "namespace gmu_iso: $(sudo -n ip netns exec gmu_iso ip -o link | awk -F': ' '{print $2}' | tr '\n' ' ')"
cd ~/run/gmupnp && sudo -n ip netns exec gmu_iso sudo -n -u $U env DISPLAY=:0 XAUTHORITY=/run/user/$UID_/gdm/Xauthority \
    XDG_RUNTIME_DIR=/run/user/$UID_ HOME=$HOME GMUPNP_AUTOTEST=1 GMUPNP_MODE=fake \
    LD_LIBRARY_PATH="$HOME/run/gmupnp/assets:/opt/gmrunner-libs" timeout -k 5 300 strace -f -qq -e trace=connect,sendto,sendmsg,bind \
    -o /tmp/gmupnp_strace.txt ./GMUPnP > ~/run/gmupnp.runner.log 2>&1 </dev/null
echo "exit code: $?"
echo "addresses in connect/sendto/sendmsg/bind:"
grep -o 'sin_addr=inet_addr("[^"]*")\|sin6_addr, "[^"]*"\|inet_pton(AF_INET6\?, "[^"]*"\|sun_path="[^"]*"' /tmp/gmupnp_strace.txt | sort | uniq -c
echo "calls: $(grep -c . /tmp/gmupnp_strace.txt)"
grep -v '127.0.0.1\|0.0.0.0\|AF_UNIX\|AF_NETLINK\|"::"\|::1\|resumed>\|exited\|killed' /tmp/gmupnp_strace.txt | grep -E 'connect|sendto|sendmsg|bind' | head -5 | sed 's/^/OTHER: /'
sudo -n ip netns del gmu_iso; rm -f /tmp/gmupnp_strace.txt
VM
    cat "$OUT/linux.txt"
else
    scp -q tools/linux/router_sim.sh ubuntuvm:gmupnp_router/ 2>/dev/null
    ssh ubuntuvm "ROUTER=$ROUTER SHOTS=${SHOTS:-} bash -s" > "$OUT/linux.txt" 2>&1 <<'VM'
R=~/gmupnp_router/router_sim.sh; U=$(id -un); UID_=$(id -u)
IP=11.22.33.44; [ "$ROUTER" = cgnat ] && IP=100.64.12.34
bash $R down >/dev/null 2>&1; bash $R up $ROUTER || { echo "ROUTER SIM FAILED"; exit 1; }
rm -rf ~/.config/GMUPnP
# watch the router's firewall for the port the test leaves open (27999)
( while sleep 0.3; do sudo -n ip netns exec gmu_rtr nft list ruleset 2>/dev/null | grep -q "dport 27999" && { echo seen > /tmp/gmupnp_seen; }; done ) &
W=$!; rm -f /tmp/gmupnp_seen
cd ~/run/gmupnp && sudo -n ip netns exec gmu_lan sudo -n -u $U env DISPLAY=:0 XAUTHORITY=/run/user/$UID_/gdm/Xauthority \
    XDG_RUNTIME_DIR=/run/user/$UID_ HOME=$HOME $([ -n "$SHOTS" ] && echo GMUPNP_SHOTS=1 || echo GMUPNP_AUTOTEST=1) GMUPNP_MODE=router GMUPNP_EXPECT_IP=$IP \
    LD_LIBRARY_PATH="$HOME/run/gmupnp/assets:/opt/gmrunner-libs" timeout -k 5 300 ./GMUPnP > ~/run/gmupnp.runner.log 2>&1 </dev/null
echo "exit code: $?"; sleep 1; kill $W 2>/dev/null
[ -f /tmp/gmupnp_seen ] && echo "ROUTER: port 27999 was open while the game ran" || echo "ROUTER: port 27999 never seen open"
sudo -n ip netns exec gmu_rtr nft list ruleset | grep -q "dport 27999" && echo "ROUTER: FAIL port 27999 still open after the game ended" || echo "ROUTER: port 27999 closed after the game ended"
L=$(find ~/.config/GMUPnP ~/run/gmupnp -name gmupnp_log.txt 2>/dev/null | head -1); [ -n "$L" ] && tail -3 "$L"; rm -f /tmp/gmupnp_seen
S=$(find ~/.config/GMUPnP ~/run/gmupnp -name gmupnp_shot.png 2>/dev/null | head -1); [ -n "$S" ] && cp "$S" ~/gmupnp_shot.png && echo "picture saved"
bash $R down >/dev/null 2>&1
VM
    cat "$OUT/linux.txt"
    [ -n "${SHOTS:-}" ] && scp -q ubuntuvm:gmupnp_shot.png "$OUT/" 2>/dev/null && ssh ubuntuvm 'rm -f ~/gmupnp_shot.png' 2>/dev/null
fi
# the test writes its lines to the runner's output too: lxrun keeps that in ~/run/<name>.runner.log
ssh ubuntuvm 'cat ~/run/gmupnp.runner.log' > "$OUT/runner.log" 2>/dev/null
grep -h "FAIL\|RESULT\|LEFT" "$OUT/runner.log" | sed 's/^\[gmupnp\] //'
ssh ubuntuvm 'rm -rf ~/run/gmupnp ~/run/gmupnp.runner.log ~/.config/GMUPnP' 2>/dev/null; ssh windowspc "rmdir /s /q $W" >/dev/null 2>&1
