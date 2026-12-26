// GMUPnP: the device's default gateway (the home router, for PCP and NAT-PMP) and the local address used to reach it.
#pragma once

#include <string>

namespace upnp_net
{
// Starts the socket library once (Windows); harmless elsewhere
void init_sockets();

// The IPv4 default gateway as dotted text, or "" when the system does not say
std::string default_gateway();

// The local IPv4 address the system would use to reach `to` ("" if there is no route). Sends nothing
std::string local_address_toward(const std::string& to);

// true for addresses that are not on the public internet: 10/8, 172.16/12, 192.168/16, 100.64/10 (CGNAT),
// 169.254/16, 127/8, 0.0.0.0 and the documentation ranges are NOT included (they are used by test setups)
bool is_private_ipv4(const std::string& ip);

// true when the text is a dotted IPv4 address
bool is_ipv4(const std::string& ip);
}  // namespace upnp_net
