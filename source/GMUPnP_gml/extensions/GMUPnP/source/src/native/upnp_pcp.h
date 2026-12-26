// GMUPnP: a small PCP client (RFC 6887): MAP requests for IPv4, ANNOUNCE to see whether the router speaks PCP.
// libnatpmp covers NAT-PMP (RFC 6886); PCP is its successor on the same UDP port 5351, so routers that speak PCP
// answer a NAT-PMP-only client with "unsupported version" and the other way round.
#pragma once

#include <cstdint>
#include <string>

namespace upnp_pcp
{
enum class Status
{
    Ok,            // the router answered with SUCCESS
    RouterError,   // the router answered with a PCP result code (see result_code)
    NatPmpOnly,    // the router answered in NAT-PMP (version 0): it does not speak PCP
    NoAnswer,      // nothing came back before the deadline
    SocketError    // a local socket call failed (see message)
};

struct Answer
{
    Status status = Status::NoAnswer;
    int result_code = 0;              // PCP result code when status is RouterError
    std::uint32_t lifetime = 0;       // seconds granted (MAP) or the error's lifetime
    std::uint32_t epoch = 0;          // the router's epoch counter
    std::uint16_t external_port = 0;  // MAP: the port given
    std::string external_ip;          // MAP: the address given ("" if none)
    std::string message;              // words for status / result_code
};

// The PCP name of a result code ("NOT_AUTHORIZED")
const char* result_name(int code);

// ANNOUNCE: true answer means the router speaks PCP. gateway and client are dotted IPv4 text
Answer announce(const std::string& gateway, const std::string& client, int timeout_ms);

// MAP: protocol 6 (TCP) or 17 (UDP). lifetime 0 deletes the mapping made with the same nonce.
// suggested_external_port 0 lets the router choose. nonce: 12 bytes, kept per mapping (renew and delete need the same)
Answer map(const std::string& gateway, const std::string& client, const std::uint8_t nonce[12], int protocol,
           std::uint16_t internal_port, std::uint16_t suggested_external_port, std::uint32_t lifetime, int timeout_ms);
}  // namespace upnp_pcp
