// GMUPnP: a small PCP client (RFC 6887). See upnp_pcp.h.
#include "upnp_pcp.h"

#include <chrono>
#include <cstring>
#include <vector>

#if defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
typedef SOCKET upnp_socket;
#define UPNP_BAD_SOCKET INVALID_SOCKET
static void upnp_close(upnp_socket s) { closesocket(s); }
#else
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/select.h>
#include <sys/socket.h>
#include <unistd.h>
typedef int upnp_socket;
#define UPNP_BAD_SOCKET (-1)
static void upnp_close(upnp_socket s) { close(s); }
#endif

namespace upnp_pcp
{
namespace
{
constexpr std::uint16_t PCP_PORT = 5351;
constexpr std::uint8_t PCP_VERSION = 2;
constexpr std::uint8_t OP_ANNOUNCE = 0;
constexpr std::uint8_t OP_MAP = 1;
constexpr std::uint8_t RESPONSE_BIT = 0x80;

using Clock = std::chrono::steady_clock;

void put16(std::uint8_t* p, std::uint16_t v) { p[0] = std::uint8_t(v >> 8); p[1] = std::uint8_t(v); }
void put32(std::uint8_t* p, std::uint32_t v)
{
    p[0] = std::uint8_t(v >> 24); p[1] = std::uint8_t(v >> 16); p[2] = std::uint8_t(v >> 8); p[3] = std::uint8_t(v);
}
std::uint16_t get16(const std::uint8_t* p) { return std::uint16_t((p[0] << 8) | p[1]); }
std::uint32_t get32(const std::uint8_t* p)
{
    return (std::uint32_t(p[0]) << 24) | (std::uint32_t(p[1]) << 16) | (std::uint32_t(p[2]) << 8) | std::uint32_t(p[3]);
}

// IPv4 as an IPv4-mapped IPv6 address (::ffff:a.b.c.d), as PCP carries every address
bool put_v4mapped(std::uint8_t* p, const std::string& ip)
{
    std::memset(p, 0, 16);
    p[10] = 0xff; p[11] = 0xff;
    if (ip.empty()) return true;  // ::ffff:0.0.0.0, "any"
    in_addr a{};
    if (inet_pton(AF_INET, ip.c_str(), &a) != 1) return false;
    std::memcpy(p + 12, &a, 4);
    return true;
}

std::string get_v4mapped(const std::uint8_t* p)
{
    static const std::uint8_t prefix[12] = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xff};
    if (std::memcmp(p, prefix, 12) != 0) return "";  // an IPv6 address: GMUPnP maps IPv4 only
    char buf[INET_ADDRSTRLEN] = {0};
    if (!inet_ntop(AF_INET, p + 12, buf, sizeof buf)) return "";
    return buf;
}

// Sends `req` to gateway:5351 and waits for an answer that `accept` takes, resending after 250, 500, 1000... ms
// (RFC 6887 asks for 3 s first; games cannot wait that long, and a lost first packet is the usual reason to resend).
template <class Accept>
Answer exchange(const std::string& gateway, const std::string& client, const std::vector<std::uint8_t>& req,
                int timeout_ms, Accept accept)
{
    Answer ans;
    sockaddr_in to{};
    to.sin_family = AF_INET;
    to.sin_port = htons(PCP_PORT);
    if (inet_pton(AF_INET, gateway.c_str(), &to.sin_addr) != 1)
    {
        ans.status = Status::SocketError;
        ans.message = "not an IPv4 router address: '" + gateway + "'";
        return ans;
    }
    upnp_socket s = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (s == UPNP_BAD_SOCKET)
    {
        ans.status = Status::SocketError;
        ans.message = "socket() failed";
        return ans;
    }
    // From the address written in the request: the router checks they match
    sockaddr_in from{};
    from.sin_family = AF_INET;
    if (!client.empty() && inet_pton(AF_INET, client.c_str(), &from.sin_addr) == 1)
        bind(s, reinterpret_cast<sockaddr*>(&from), sizeof from);
    if (connect(s, reinterpret_cast<sockaddr*>(&to), sizeof to) != 0)
    {
        upnp_close(s);
        ans.status = Status::SocketError;
        ans.message = "cannot reach the router at " + gateway;
        return ans;
    }
    const auto deadline = Clock::now() + std::chrono::milliseconds(timeout_ms < 50 ? 50 : timeout_ms);
    int wait_ms = 250;
    std::uint8_t buf[1100];
    while (Clock::now() < deadline)
    {
        if (send(s, reinterpret_cast<const char*>(req.data()), static_cast<int>(req.size()), 0) < 0)
        {
            ans.status = Status::SocketError;
            ans.message = "send to " + gateway + " failed";
            break;
        }
        const auto resend_at = Clock::now() + std::chrono::milliseconds(wait_ms);
        wait_ms *= 2;
        bool done = false;
        for (;;)
        {
            auto now = Clock::now();
            auto until = resend_at < deadline ? resend_at : deadline;
            if (now >= until) break;
            auto left = std::chrono::duration_cast<std::chrono::microseconds>(until - now).count();
            fd_set rd;
            FD_ZERO(&rd);
            FD_SET(s, &rd);
            timeval tv;
            tv.tv_sec = static_cast<long>(left / 1000000);
            tv.tv_usec = static_cast<long>(left % 1000000);
            int r = select(static_cast<int>(s) + 1, &rd, nullptr, nullptr, &tv);
            if (r <= 0) continue;
            int n = static_cast<int>(recv(s, reinterpret_cast<char*>(buf), sizeof buf, 0));
            if (n < 4) continue;  // ICMP "port unreachable" comes here as an error on some systems: keep waiting
            if (buf[0] == 0)
            {
                // A NAT-PMP answer (version 0) to our version 2: the router does not speak PCP
                ans.status = Status::NatPmpOnly;
                ans.message = "the router answers NAT-PMP, not PCP";
                done = true;
                break;
            }
            if (buf[0] != PCP_VERSION || n < 24 || !(buf[1] & RESPONSE_BIT)) continue;
            if (accept(buf, n, ans))
            {
                done = true;
                break;
            }
        }
        if (done || ans.status == Status::SocketError) break;
    }
    upnp_close(s);
    if (ans.status == Status::NoAnswer && ans.message.empty()) ans.message = "no PCP answer from " + gateway;
    return ans;
}

void read_header(const std::uint8_t* b, Answer& a)
{
    a.result_code = b[3];
    a.lifetime = get32(b + 4);
    a.epoch = get32(b + 8);
    if (a.result_code == 0)
    {
        a.status = Status::Ok;
        a.message = "";
    }
    else
    {
        a.status = Status::RouterError;
        a.message = std::string("the router refused (PCP ") + result_name(a.result_code) + ")";
    }
}

std::vector<std::uint8_t> header(std::uint8_t opcode, std::uint32_t lifetime, const std::string& client, bool& ok)
{
    std::vector<std::uint8_t> r(24, 0);
    r[0] = PCP_VERSION;
    r[1] = opcode;
    put32(&r[4], lifetime);
    ok = put_v4mapped(&r[8], client);
    return r;
}
}  // namespace

const char* result_name(int code)
{
    switch (code)
    {
    case 0: return "SUCCESS";
    case 1: return "UNSUPP_VERSION";
    case 2: return "NOT_AUTHORIZED";
    case 3: return "MALFORMED_REQUEST";
    case 4: return "UNSUPP_OPCODE";
    case 5: return "UNSUPP_OPTION";
    case 6: return "MALFORMED_OPTION";
    case 7: return "NETWORK_FAILURE";
    case 8: return "NO_RESOURCES";
    case 9: return "UNSUPP_PROTOCOL";
    case 10: return "USER_EX_QUOTA";
    case 11: return "CANNOT_PROVIDE_EXTERNAL";
    case 12: return "ADDRESS_MISMATCH";
    case 13: return "EXCESSIVE_REMOTE_PEERS";
    default: return "unknown result";
    }
}

Answer announce(const std::string& gateway, const std::string& client, int timeout_ms)
{
    bool ok = true;
    auto req = header(OP_ANNOUNCE, 0, client, ok);
    if (!ok)
    {
        Answer a;
        a.status = Status::SocketError;
        a.message = "not an IPv4 address: '" + client + "'";
        return a;
    }
    return exchange(gateway, client, req, timeout_ms, [](const std::uint8_t* b, int, Answer& a) {
        if ((b[1] & 0x7f) != OP_ANNOUNCE) return false;
        read_header(b, a);
        return true;
    });
}

Answer map(const std::string& gateway, const std::string& client, const std::uint8_t nonce[12], int protocol,
           std::uint16_t internal_port, std::uint16_t suggested_external_port, std::uint32_t lifetime, int timeout_ms)
{
    bool ok = true;
    auto req = header(OP_MAP, lifetime, client, ok);
    if (!ok)
    {
        Answer a;
        a.status = Status::SocketError;
        a.message = "not an IPv4 address: '" + client + "'";
        return a;
    }
    req.resize(24 + 36, 0);
    std::uint8_t* m = &req[24];
    std::memcpy(m, nonce, 12);
    m[12] = std::uint8_t(protocol);
    put16(m + 16, internal_port);
    put16(m + 18, suggested_external_port);
    put_v4mapped(m + 20, "");
    std::vector<std::uint8_t> want(nonce, nonce + 12);
    return exchange(gateway, client, req, timeout_ms, [&](const std::uint8_t* b, int n, Answer& a) {
        if ((b[1] & 0x7f) != OP_MAP) return false;
        if (n < 24 + 36)
        {
            // An error answer may come without the opcode data
            if (b[3] == 0) return false;
            read_header(b, a);
            return true;
        }
        const std::uint8_t* d = b + 24;
        if (std::memcmp(d, want.data(), 12) != 0) return false;  // an answer to someone else's request
        read_header(b, a);
        if (a.status == Status::Ok)
        {
            a.external_port = get16(d + 18);
            a.external_ip = get_v4mapped(d + 20);
        }
        return true;
    });
}
}  // namespace upnp_pcp
