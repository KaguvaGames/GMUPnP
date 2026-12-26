# GMUPnP API

Written by `tools/make_api_docs.py` from the comments in `spec.gmidl`; edit those, not this file.

GMUPnP: opens a port on the player's router so other players can reach a game they host.
It speaks the three ways home routers offer for this:
 - UPnP IGD (the most common): found with an SSDP search on the local network (miniupnpc);
 - PCP (RFC 6887) and its older form NAT-PMP (RFC 6886), mostly Apple and some other routers (libnatpmp + our PCP).

How a host uses it:
 1. upnp_add_port(UpnpProtocol.Udp, 7777, 0, 0, "My Game", on_done): finds the router by itself the first time, asks
    it to send outside traffic for port 7777 to this device, and keeps the mapping alive while the game runs.
 2. on_done(result) says whether it worked (result.success), the port players outside should use
    (result.external_port) and the address to give them (result.external_ip).
 3. upnp_remove_port, or nothing: every mapping this game added is removed when the game ends (upnp_shutdown).

Every upnp_* function that talks to the router returns at once with a request number (> 0) or a negative UpnpError,
and calls its callback exactly once with a UpnpResult, also when it fails (the error is in result.error). Callbacks
come on the game's thread, a frame or more later, in the order the requests were made. Things that happen later by
themselves (a mapping renewed or lost) go to the function given to upnp_set_listener.

Not every router helps: UPnP may be switched off, the router may refuse, or the player may be behind a second router
or the internet provider's own NAT (CGNAT). GMUPnP says which (UpnpError, result.double_nat); a game should then fall
back to a relay or another way to connect. In a browser (HTML5) every function answers NotSupported.


## Enums

### enum UpnpError

| Name | Value | Meaning |
|---|---|---|
| `UpnpError.Ok` | 0 |  |
| `UpnpError.InvalidArgument` | -1 | a port out of 1..65535, an unknown protocol, a bad address in UpnpOptions |
| `UpnpError.NotSupported` | -2 | not on this platform (HTML5) |
| `UpnpError.Busy` | -3 | too many requests waiting (64): wait for some callbacks first |
| `UpnpError.NoRouter` | -4 | no router answered: UPnP / NAT-PMP / PCP is off, or the network has none |
| `UpnpError.Refused` | -5 | the router answered but said no (not allowed, out of resources, ...): see message |
| `UpnpError.Conflict` | -6 | the external port is already mapped to another device |
| `UpnpError.NotFound` | -7 | upnp_remove_port: no such mapping |
| `UpnpError.Timeout` | -8 | the router stopped answering in the middle of a request |
| `UpnpError.Failed` | -9 | anything else (a network error on this device): see message |
| `UpnpError.Cancelled` | -10 | upnp_shutdown came before the request was done |

### enum UpnpRouterType

Which way GMUPnP talks to the router

| Name | Value | Meaning |
|---|---|---|
| `UpnpRouterType.None` | 0 | no router found (yet) |
| `UpnpRouterType.Igd` | 1 | UPnP Internet Gateway Device |
| `UpnpRouterType.Pcp` | 2 | Port Control Protocol |
| `UpnpRouterType.NatPmp` | 3 | NAT Port Mapping Protocol |

### enum UpnpProtocol

| Name | Value | Meaning |
|---|---|---|
| `UpnpProtocol.Tcp` | 1 |  |
| `UpnpProtocol.Udp` | 2 |  |

### enum UpnpRouterTypeMask

Bits for UpnpOptions.router_types

| Name | Value | Meaning |
|---|---|---|
| `UpnpRouterTypeMask.Igd` | 1 |  |
| `UpnpRouterTypeMask.Pcp` | 2 |  |
| `UpnpRouterTypeMask.NatPmp` | 4 |  |
| `UpnpRouterTypeMask.All` | 7 |  |

### enum UpnpState

| Name | Value | Meaning |
|---|---|---|
| `UpnpState.Idle` | 0 | nothing asked yet (or after upnp_set_options / upnp_shutdown) |
| `UpnpState.Discovering` | 1 | looking for the router |
| `UpnpState.Ready` | 2 | a router was found: upnp_get_router_type says which |
| `UpnpState.NoRouter` | 3 | the last search found none |

### enum UpnpResultKind

UpnpResult.kind: which request (or which background event) the result is for

| Name | Value | Meaning |
|---|---|---|
| `UpnpResultKind.Discover` | 1 |  |
| `UpnpResultKind.ExternalIp` | 2 |  |
| `UpnpResultKind.AddPort` | 3 |  |
| `UpnpResultKind.RemovePort` | 4 |  |
| `UpnpResultKind.ListPorts` | 5 |  |
| `UpnpResultKind.RemoveAll` | 6 |  |
| `UpnpResultKind.Renewed` | 7 | listener: a mapping was renewed (lifetime runs again) |
| `UpnpResultKind.RenewFailed` | 8 | listener: the router did not renew it; GMUPnP tries again, the mapping may be gone |
| `UpnpResultKind.Lost` | 9 | listener: renewing failed until the mapping ran out; it is no longer counted as ours |

## Structs

### struct UpnpOptions

Settings for upnp_set_options. Every field may be left out

| Field | Type | Meaning |
|---|---|---|
| `timeout_ms` | Struct or undefined | How long to wait for routers to answer a search, in milliseconds. Default 2000 (100..10000) |
| `router_types` | Struct or undefined | Which ways to try, UpnpRouterTypeMask bits. Default All. When several answer, IGD is used first, then PCP, then NAT-PMP |
| `gateway` | Struct or undefined | The router's address for PCP and NAT-PMP ("192.168.0.1"). Default: the device's default gateway |
| `igd_url` | Struct or undefined | The router's UPnP description URL ("http://192.168.0.1:5000/rootDesc.xml"): skips the SSDP search |
| `multicast_if` | Struct or undefined | The local address (or interface name, on Linux) to send the SSDP search from. Default: the system's choice |
| `internal_client` | Struct or undefined | The local address the router should forward to. Default: this device's address on the router's network. Set it to forward to another computer of the same network (a dedicated server) |
| `auto_renew` | Struct or undefined | false: mappings are not renewed by themselves (they end after their lifetime). Default true |

### struct UpnpMapping

One port mapping on the router

| Field | Type | Meaning |
|---|---|---|
| `protocol` | Real | UpnpProtocol |
| `external_port` | Real |  |
| `internal_port` | Real |  |
| `internal_client` | String | The local address the router forwards to |
| `description` | String |  |
| `lifetime` | Real | Seconds left before the router drops it (0 = permanent, or not known) |
| `enabled` | Bool |  |
| `mine` | Bool | true when this game added it (and will remove it at the end) |

### struct UpnpResult

What every callback gets

| Field | Type | Meaning |
|---|---|---|
| `kind` | Real | UpnpResultKind |
| `request` | Real | The number the request returned (0 for listener events) |
| `success` | Bool | true when it worked; else error (a UpnpError) and message say why |
| `error` | Real |  |
| `message` | String |  |
| `router_type` | Real | The router used (UpnpRouterType) and what is known about it |
| `router_name` | String | The router's name and model from its UPnP description ("" for PCP / NAT-PMP) |
| `router_address` | String | The router's address on the local network |
| `local_address` | String | This device's address on the router's network |
| `external_ip` | String | The router's outside address: what players elsewhere connect to ("" when not known) |
| `double_nat` | Bool | true when external_ip is itself a private or CGNAT address: there is another NAT in front of this router, so players on the internet probably still cannot connect. Use a relay or another way to connect then |
| `protocol` | Real | AddPort, RemovePort, Renewed, RenewFailed, Lost: the mapping (UpnpProtocol, ports, the address forwarded to) |
| `external_port` | Real |  |
| `internal_port` | Real |  |
| `internal_client` | String |  |
| `description` | String |  |
| `lifetime` | Real | Seconds the router granted (0 = permanent: this router only keeps mappings until it is told to remove them) |
| `count` | Real | RemoveAll: how many mappings were removed. ListPorts: how many are listed |
| `mappings` | Struct or undefined | ListPorts: the mappings. IGD routers list every mapping they have; PCP and NAT-PMP cannot be asked, so only this game's own are listed for them |
| `elapsed_ms` | Real | How long the request took, in milliseconds |

## General

### upnp_get_version()

"GMUPnP 1.0.0 (miniupnpc 2.3.5, libnatpmp 20230423)"; "GMUPnP 1.0.0 (browser)" in a browser

Returns: String.

### upnp_last_error()

Why the last call that failed failed ("" after a call that worked)

Returns: String.

### upnp_is_supported()

true where GMUPnP can work: Windows, macOS, Linux, Android, iOS. false in a browser

Returns: Bool.

### upnp_set_options(options)

Changes the settings (see UpnpOptions). Forgets the router found before, so the next request searches again.
Returns a UpnpError

Returns: Real.

### upnp_set_listener(on_event)

on_event(UpnpResult) gets the things that happen by themselves: Renewed, RenewFailed, Lost. Replaces the listener
set before. Returns a UpnpError

Returns: Real.

### upnp_clear_listener()

No more listener events

Returns: Real.

### upnp_shutdown()

Removes every mapping this game added (waits for the router up to about 3 seconds in all), cancels the requests
that wait (their callbacks get Cancelled) and stops GMUPnP's thread. Called by itself when the game ends; GMUPnP
starts again by itself at the next request

Returns: Real.

## Requests to the router (each calls on_done(UpnpResult) once)

### upnp_discover(on_done)

Looks for the router again (the other requests do it by themselves the first time). on_done gets router_type,
router_name, router_address, local_address, external_ip and double_nat. Returns the request number or a UpnpError

Returns: Real.

### upnp_get_external_ip(on_done)

Asks the router for its outside address: on_done gets external_ip and double_nat

Returns: Real.

### upnp_add_port(protocol, internal_port, external_port, lifetime, description, on_done)

Asks the router to forward an outside port to internal_port of this device.
- protocol: UpnpProtocol.Tcp or Udp (call twice for both).
- external_port: the outside port; 0 = the same number as internal_port. If that one is taken by another device,
     0 also tries the next ports (up to 8 more); a port you name is used or fails with Conflict.
- lifetime: seconds the router keeps it; 0 = 3600 (600 on Android and iOS). GMUPnP renews it before it runs out while the game runs
     (UpnpOptions.auto_renew), and removes it when the game ends.
- description: shown in the router's list ("" = "GMUPnP"). Up to 64 characters are sent.
on_done gets success, external_ip, external_port, internal_port, internal_client and lifetime.

Returns: Real.

### upnp_remove_port(protocol, external_port, on_done)

Removes a mapping by its outside port. Also works for mappings another program made on this device (IGD)

Returns: Real.

### upnp_list_ports(on_done)

Lists the router's mappings (result.mappings, result.count)

Returns: Real.

### upnp_remove_all(on_done)

Removes every mapping this game added (result.count = how many)

Returns: Real.

## What is known now (no waiting)

### upnp_get_state()

A UpnpState

Returns: Real.

### upnp_get_router_type()

A UpnpRouterType

Returns: Real.

### upnp_get_external_ip_cached()

The last outside address the router gave ("" before)

Returns: String.

### upnp_get_local_address()

This device's address on the router's network ("" before a router was found)

Returns: String.

### upnp_get_router_address()

The router's address ("" before one was found)

Returns: String.

### upnp_get_mapping_count()

How many mappings this game has on the router now

Returns: Real.

### upnp_get_pending_count()

Requests waiting or running

Returns: Real.
