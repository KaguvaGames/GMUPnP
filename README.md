# GMUPnP

Lets a GameMaker game open a port on the player's home router, so other players can join a game the player hosts. It
finds the router, reads the router's outside (public) address, opens and closes TCP and UDP ports, lists the router's
open ports, and closes the ones it opened when the game ends. Every function starts with `upnp_`.

![The demo inside a simulated home network: router found, outside address, two ports opened, listed and closed](docs/shot.png)

- **All three ways routers offer:** UPnP IGD (most home routers), PCP (RFC 6887) and NAT-PMP (RFC 6886, mostly Apple
  routers and some others). GMUPnP tries them together and uses the first that works. UPnP IGD comes from
  [miniupnpc](http://miniupnp.free.fr) and NAT-PMP from libnatpmp (both BSD); the PCP client is GMUPnP's own.
- **Nothing to look after:** each port is opened with a lifetime (an hour by default, 10 minutes on phones) and renewed before it runs out
  while the game runs. If the router forgets it, the game is told. When the game ends, GMUPnP closes every port it opened.
- **Never blocks the game:** requests run on a thread of their own. Each one calls its callback once with a result struct,
  also when it fails: no polling.
- **Clear answers when it can't work:** no router found (UPnP switched off), the router said no, the port is taken by
  another device, or the player is behind a second NAT (CGNAT or two routers), where an open port still doesn't help.
  The game can then switch to a relay or another way to connect.
- **Platforms:** Windows, macOS, Linux, Android and iOS. In a browser (HTML5) every function answers `NotSupported`:
  web pages can't talk to the router.

```gml
// When the player starts hosting on port 7777
upnp_add_port(UpnpProtocol.Udp, 7777, 0, 0, "My Game", function(r) {
    if (r.success) {
        // tell your lobby server, or show the player, where others can reach them
        show_debug_message("Players can join at " + r.external_ip + ":" + string(r.external_port));
        if (r.double_nat) show_debug_message("...but there is another NAT in front of this router: use a relay");
    } else {
        show_debug_message("No open port (" + string(r.error) + "): " + r.message);   // e.g. UpnpError.NoRouter
    }
});

// When the player stops hosting (or nothing: GMUPnP closes it when the game ends)
upnp_remove_port(UpnpProtocol.Udp, 7777, function(r) { });

// Optional: hear when a port is renewed, can't be renewed, or was lost
upnp_set_listener(function(r) {
    if (r.kind == UpnpResultKind.Lost) show_debug_message("The router dropped port " + string(r.external_port));
});
```

All 20 functions, the enums and the result struct: [docs/API.md](docs/API.md).

## When to use it

**A good choice for:**

- Letting a player host a game at home: the router opens the port, with no settings to change by hand.
- Telling the player clearly when it can't work, so the game can offer another way.

**Better with something else:**

- Players on mobile networks, or whose router refuses: an open port isn't enough there, so use GMWebRTC with a relay.
- Games on one home network: GameMaker's own network functions work without opening any port.
- Bigger online games: a rented server is reachable by everybody. No real router was tested yet, only pretend ones.

## Install

Copy into your project, from `source/GMUPnP_gml`: the extensions `GMUPnP` and `ExtensionCore`, and the scripts
`GMUPnP_API`, `ExtensionCore_api` and `ExtensionCore_exports`. Or import those folders of the demo project with
GameMaker's Local Package import.

The extension adds what each platform needs:

- **Android:** the permissions `CHANGE_WIFI_MULTICAST_STATE`, `ACCESS_NETWORK_STATE` and `ACCESS_WIFI_STATE` (the router
  search is a multicast on the Wi-Fi network).
- **iOS:** an `NSLocalNetworkUsageDescription` text, because iOS 14 and later ask the player before an app talks to
  devices on the local network. Change the text in the extension's iOS settings to suit your game. iOS 15 or later.

## Good to know

- **On phones a port can outlive the game.** iOS never ends an app through `game_end`, and Android often stops apps
  without warning. Then GMUPnP's final function doesn't run, and the port stays open on the router until its lifetime
  runs out (the self-test saw this on the iOS simulator and the Android emulator). So on Android and iOS a port asked
  for with lifetime 0 lasts 10 minutes, not an hour as elsewhere, and GMUPnP renews it every 5 minutes while the game
  runs. Call `upnp_remove_all` when the player stops hosting.
- **The first request takes up to 2 seconds:** the router search waits that long for answers (`UpnpOptions.timeout_ms`).
  Later requests take tens of milliseconds. Call `upnp_discover` early, for example when the host menu opens.
- **An open port is not always enough.** If `result.double_nat` is true, the router's own outside address is private
  (CGNAT or a second router), and players outside still can't reach the host. Many mobile networks are like this.
- **Port 0 for "any".** `external_port = 0` asks for the same number as the game's port, and tries the next 8 if another
  device has it. The result says which port the router gave.
- **PCP and NAT-PMP only open ports for this device,** and only list and close the ones this game opened. UPnP IGD can
  also forward to another computer on the network (`UpnpOptions.internal_client`) and lists every port on the router.

## The demo

Open `source/GMUPnP_gml/GMUPnP.yyp` and run it. Its buttons (or the keys 1 to 7) find the router, read the outside
address, open UDP port 27015 and TCP port 27016, list the router's ports, close the UDP port and close everything. The
left side shows what GMUPnP knows right now; the right side shows each answer as it arrives. **Running it on your own
network really opens ports on your router** (and closes them when you quit).

## Tested

**No real router was tested.** Every test ran against a router simulated on a Linux virtual machine: miniupnpd 2.3.14
(the UPnP IGD, PCP and NAT-PMP server that many real routers run), in network namespaces with a fake outside address,
`tools/linux/router_sim.sh`. Nothing ever touched the testers' own home router: the tests on the other machines reached
the simulated router only by HTTP through an SSH tunnel, with the router search and PCP/NAT-PMP switched off.

**The real phones tested against a small fake router inside the app,** never the home router they were connected to.
In `mode=fake` the self-test starts `scr_fake_router` on the phone itself: a minimal UPnP IGD (a raw TCP server in GML
that answers the description and the SOAP actions GMUPnP uses) and a PCP / NAT-PMP responder on UDP port 5351, both on
127.0.0.1. Every request names that address (`igd_url` and `gateway`), so GMUPnP sends no search and no packet to the
router. This was checked before the phones: on Linux the same build ran in a network namespace that has only loopback,
under strace, and every address the game sent to or connected to was 127.0.0.1 (or a local Unix socket). On the Android
emulator, Android's own traffic counter for the app showed 312 packets sent and 304 received, the same both ways as
loopback traffic is; the 8 extra sent are the self-test's own PCP and NAT-PMP probes to 127.0.0.1 before the fake router
starts (328 bytes, exactly 4 of each). It proves GMUPnP's requests and answers work on the phones; how a real router
behaves is still only tested with miniupnpd.

On Android the self-test APK must not be debuggable: GameMaker 2024.14's runner aborts as soon as GML opens a UDP socket
in a debuggable app (Android's JNI checks catch a wrong return type in its `AcquireMulticastLock` call), and the fake
router needs one. `tools/windows/apk.ps1` builds it non-debuggable unless given `-Debuggable`.

1. **The native core** (`tests/core`, Linux, inside the simulated network): every request with all three router types,
   and real UDP and TCP packets sent from the simulated internet to the outside address arrived at the device through
   each mapping and stopped after it was closed. Also: a port taken by another device (Conflict, and the automatic next
   port), renewals by the clock, refusals, CGNAT (double NAT seen with all three types), and no router (an answer in under
   3 seconds). 159 checks, all passed.
2. **The GameMaker self-test** (in the demo project, `GMUPNP_AUTOTEST=1`). It checks arguments, the "no router" answer,
   64 requests in the queue plus 6 told Busy, and `upnp_shutdown` cancelling the rest. Then, against the router, it finds
   the router and reads the outside address, opens UDP and TCP ports, lists them, and closes one and then all. It presses
   every demo button once. Last, it leaves one port open and checks on the router, after the game has quit, that the
   final function closed it.

| Platform | Router | Passed | Failed | Port closed when the game ended |
|---|---|---|---|---|
| Linux (Ubuntu VM, inside the simulated network) | IGD, PCP and NAT-PMP, found by searching | 206 | 0 | yes (router firewall checked during and after) |
| Windows 10 (desktop PC) | IGD through the tunnel | 108 | 0 | yes |
| macOS (Mac mini, Apple silicon) | IGD through the tunnel | 108 | 0 | yes |
| iOS (simulator) | IGD through the tunnel | 108 | 0 | **no**: iOS apps don't quit (see above) |
| Android (emulator, arm64) | IGD through the tunnel | 108 | 0 | **no**: the app was stopped without running it (see above) |
| Linux, `mode=fake`, network with only loopback | the fake router in the app: IGD, PCP and NAT-PMP | 212 | 0 | - (none left open) |
| Android emulator, `mode=fake` | the fake router in the app: IGD, PCP and NAT-PMP | 212 | 0 | - (none left open) |
| **iPhone 13** (real phone) | the fake router in the app: IGD, PCP and NAT-PMP | 212 | 0 | - (none left open) |
| **Pixel 9** (real phone) | the fake router in the app: IGD, PCP and NAT-PMP | 212 | 0 | - (none left open) |
| HTML5 (Chromium, the Claude app's browser) | none: every call answers NotSupported and still calls back | 19 | 0 | - |

All are VM builds of GameMaker 2024.14.4.268. The HTML5 page ran hidden, so its frames were driven by a timer instead of
the browser's animation frames.

### How long requests take

Measured in the self-test against the simulated router: milliseconds from the request to its answer on GMUPnP's thread
(`result.elapsed_ms`). The game gets the callback on its next frame. A real router on Wi-Fi will be slower than this
virtual network.

| Case | Time |
|---|---|
| Find a UPnP router by searching (the search always waits its whole `timeout_ms`, 2 s) | 2,084 ms |
| Find a PCP or NAT-PMP router | 3 ms / under 1 ms |
| Open, list or close a port on the simulated network (IGD, PCP, NAT-PMP) | 8 ms or less |
| Answer "no router" (`timeout_ms` 500, nothing listening) | 252 ms |
| Through two SSH tunnels (macOS to the router): find it by `igd_url`, then open a port | 514 ms, then 94 ms |

On the phones and with `mode=fake`, a request answered by the fake router takes 17 to 100 ms (iPhone 13 and Pixel 9
alike: finding it 17 ms for NAT-PMP, about 50 ms for PCP, 100 ms for UPnP IGD; opening a port 33 ms), mostly the wait for the game's next frame,
since the fake router runs in the game's own network events.

**Never tried:** real routers (of any brand), real phones talking to a real router, Wi-Fi networks with several routers, IPv6 (GMUPnP opens IPv4
ports only), YYC builds, consoles.

## Building the native part

The extension is made with YoYo Games' extgen (the API is in
`source/GMUPnP_gml/extensions/GMUPnP/source/spec.gmidl`). The C++ is in `src/native/`: `GMUPnP_native.cpp` (requests,
worker thread, renewals), `upnp_pcp.cpp` (the PCP client) and `upnp_gateway.cpp` (finding the default gateway on each
platform). miniupnpc and libnatpmp are in `source/third_party` (versions and checksums in `VERSION.txt`). The scripts in
`tools/` build each platform: `windows/build_dll.ps1`, `linux/build_so.sh`, `windows/android_ndk.sh` (any machine with an
NDK), and on a Mac CMake's `macos-release` preset and `mac/run_ios_sim.sh` (xcframework). `linux/build_miniupnpd.sh` and
`linux/router_sim.sh` make the test router; `tunnel_router.sh` lends it to the other machines. The compiled libraries are
in the repository, so you don't need to build anything to use GMUPnP.

## How it compares

Checked on 25 December 2026. GameMaker has no way of its own to open router ports. Kaguva Games' other networking
extensions (GameNetworkingSockets, GMWebRTC and others) cross NATs with STUN and relays, which is a different method.
The only other GameMaker asset for this that we found is old and no longer kept up. We didn't test it, so we don't
compare features.

## Support

GMUPnP is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games on
Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

Free for any purpose, also in games you sell, with one line in the credits: "Uses GMUPnP by Kaguva Games". See
[LICENSE](LICENSE).

GMUPnP isn't made or endorsed by the authors of miniupnpc, libnatpmp or miniupnpd, or by YoYo Games. Other people's work
inside it (miniupnpc and libnatpmp, BSD 3-Clause) is listed in [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).
