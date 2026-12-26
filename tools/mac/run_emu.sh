#!/bin/bash
# Runs the autotest APK (tools/windows/apk.ps1 -Autotest) on the Mac mini's Android emulator until its result line,
# and leaves its log, its screenshots and logcat in ~/emu/com.kaguva.gmupnp/.
# Usage (on the Mac): bash run_emu.sh <apk> [seconds]. Takes the same lock as ~/tools/emu_run.sh: one user at a time.
# CAPTURE=1: records every packet the emulated phone sends out (the emulator console's network capture) and counts
# router traffic in it: SSDP (UDP 1900), PCP / NAT-PMP (UDP 5350-5351) and anything to the virtual router or host.
# (This emulator's capture records nothing at all.) Always: the app's own traffic counters (Android's per-app BPF stats),
# split by interface, read before uninstalling: the router inside the app (mode=fake) shows only on lo.
export JAVA_HOME=~/tools/jdk17/Contents/Home ANDROID_HOME=~/Library/Android/sdk
A="$ANDROID_HOME/platform-tools/adb -s emulator-5554"; P=com.kaguva.gmupnp; O=~/emu/$P; L=~/emu/.lock
for i in $(seq 1 240); do
    mkdir $L 2>/dev/null && { echo $$ > $L/pid; break; }
    H=$(cat $L/pid 2>/dev/null); [ -n "$H" ] && ! kill -0 $H 2>/dev/null && rm -rf $L
    sleep 5
done
[ "$(cat $L/pid 2>/dev/null)" = $$ ] || { echo "emulator busy"; exit 9; }
trap 'rm -rf $L' EXIT
bash ~/tools/emu_start.sh </dev/null >/dev/null 2>&1
rm -rf $O; mkdir -p $O
ACT=$($ANDROID_HOME/build-tools/35.0.0/aapt2 dump badging "$1" 2>/dev/null | sed -n "s/^launchable-activity: name='\([^']*\)'.*/\1/p" | head -1)
$A uninstall $P >/dev/null 2>&1; $A install -r -g "$1" 2>&1 | tail -1
emu_console() {  # one command to the emulator console (port 5554), after its auth line
    local T; T=$(cat ~/.emulator_console_auth_token 2>/dev/null)
    exec 3<>/dev/tcp/127.0.0.1/5554 || return 1
    printf 'auth %s\r\n%s\r\nquit\r\n' "$T" "$1" >&3; sleep 1; cat <&3 | tr -d '\r' | grep -E "^OK|^KO" | tail -1; exec 3>&-
}
PC=~/.android/avd/gmphone.avd/gmupnp_net.pcap   # the console writes captures only into the AVD's folder
[ -n "$CAPTURE" ] && { rm -f $PC; echo "capture start: $(emu_console "network capture start gmupnp_net.pcap")"; }
$A logcat -c; $A shell am start -W -n "$P/$ACT" 2>&1 | grep -E 'Status|TotalTime|Error'
E=$(( $(date +%s) + ${2:-240} )); R="time limit"
while [ $(date +%s) -lt $E ]; do sleep 3
    # Android keeps the process after game_end: wait for the result line, not for the process
    $A logcat -d 2>/dev/null | grep -q 'RESULT=' && { R="result line"; $A shell dumpsys netstats --uid </dev/null | tr -d '\r' > $O/netstats_end.txt; sleep 8; break; }
    $A shell pidof $P >/dev/null || { R="app gone"; break; }
done
echo "end: $R"
if [ -n "$CAPTURE" ]; then
    echo "capture stop: $(emu_console "network capture stop")"; mv $PC $O/net.pcap 2>/dev/null
    echo "packets out of the phone: $(tcpdump -nr $O/net.pcap 2>/dev/null | wc -l | tr -d ' ')"
    echo "router traffic (SSDP, PCP, NAT-PMP, to 10.0.2.1/10.0.2.2): $(tcpdump -nr $O/net.pcap 'udp port 1900 or udp portrange 5350-5351 or host 10.0.2.1 or host 10.0.2.2 or dst net 239.0.0.0/8' 2>/dev/null | wc -l | tr -d ' ')"
fi
$A logcat -d > $O/logcat.txt
$A shell run-as $P ls files | tr -d '\r' | grep gmupnp_ | while read -r f; do $A exec-out run-as $P cat files/$f > $O/$f </dev/null; done
grep -E 'FATAL|signal [0-9]+ \(SIG|UnsatisfiedLink|dlopen failed' $O/logcat.txt | head -8
U=$($A shell dumpsys package $P | tr -d '\r' | grep -m1 -o -E '(appId|userId)=[0-9]+' | cut -d= -f2)
N=$($A shell dumpsys netstats --uid | tr -d '\r' | awk -v u="$U" '/mAppUidStatsMap:/{m=1;next} m&&/^  m/{m=0} m&&$1==u{print "rx " $2 " bytes " $3 " packets, tx " $4 " bytes " $5 " packets"}')
echo "app's traffic counter (BPF, every interface) for uid $U: ${N:-none}"
# the same, split by interface (stats maps A and B hold what was counted since the last poll)
awk -v u="$U" '/mStatsMap[AB]:/{m=1;next} /mIfaceStatsMap:/{m=0} m&&$4==u{print "  by interface (at the result line): " $2 " rx " $6 " bytes " $7 " packets, tx " $8 " bytes " $9 " packets"}' $O/netstats_end.txt
$A shell dumpsys netstats --uid | tr -d '\r' | grep -c "uid=$U " | sed 's/^/  entries for the uid in the per-network history (loopback has none): /'
$A shell am force-stop $P; $A uninstall $P >/dev/null
# a non-debuggable APK has no run-as: then the self-test's lines come from logcat
[ -s $O/gmupnp_log.txt ] || grep -a "\[gmupnp\] " $O/logcat.txt | sed 's/.*\[gmupnp\] //' > $O/gmupnp_log.txt
grep -E "FAIL|RESULT|LEFT" $O/gmupnp_log.txt
