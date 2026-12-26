// GMUPnP: the device's default gateway and local address. See upnp_gateway.h.
//
// Windows: GetBestRoute. Linux: /proc/net/route. Android: /proc/net/route is closed to apps since Android 10, so a
// netlink route dump (RTM_GETROUTE, still open to apps). macOS and iOS: sysctl NET_RT_FLAGS (iOS's SDK lacks
// <net/route.h>, so the few kernel structures needed are written out here; their layout is part of the kernel ABI).
// libnatpmp's getdefaultgateway() is replaced by ours (its getgateway.c is not built).
#include "upnp_gateway.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <string>
#include <vector>

#if defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#include <iphlpapi.h>
#else
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>
#endif

#if defined(__linux__)
#include <linux/netlink.h>
#include <linux/rtnetlink.h>
#include <fstream>
#include <sstream>
#endif

#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <sys/sysctl.h>
#include <sys/types.h>
#if TARGET_OS_IPHONE
// From xnu bsd/net/route.h (not in the iOS SDK)
struct upnp_rt_metrics
{
    u_int32_t rmx_locks, rmx_mtu, rmx_hopcount;
    int32_t rmx_expire;
    u_int32_t rmx_recvpipe, rmx_sendpipe, rmx_ssthresh, rmx_rtt, rmx_rttvar, rmx_pksent, rmx_state;
    u_int32_t rmx_filler[3];
};
struct upnp_rt_msghdr
{
    u_short rtm_msglen;
    u_char rtm_version;
    u_char rtm_type;
    u_short rtm_index;
    int rtm_flags;
    int rtm_addrs;
    pid_t rtm_pid;
    int rtm_seq;
    int rtm_errno;
    int rtm_use;
    u_int32_t rtm_inits;
    struct upnp_rt_metrics rtm_rmx;
};
#define UPNP_RTF_GATEWAY 0x2
#define UPNP_RTA_DST 0x1
#define UPNP_RTA_GATEWAY 0x2
#define UPNP_NET_RT_FLAGS 2
#else
#include <net/route.h>
typedef struct rt_msghdr upnp_rt_msghdr;
#define UPNP_RTF_GATEWAY RTF_GATEWAY
#define UPNP_RTA_DST RTA_DST
#define UPNP_RTA_GATEWAY RTA_GATEWAY
#define UPNP_NET_RT_FLAGS NET_RT_FLAGS
#endif
#endif

namespace upnp_net
{
namespace
{
std::string to_text(const in_addr& a)
{
    char buf[INET_ADDRSTRLEN] = {0};
    if (!inet_ntop(AF_INET, &a, buf, sizeof buf)) return "";
    return buf;
}

std::uint32_t host_order(const std::string& ip)
{
    in_addr a{};
    if (inet_pton(AF_INET, ip.c_str(), &a) != 1) return 0;
    return ntohl(a.s_addr);
}

#if defined(__linux__)
std::string from_proc_route()
{
    std::ifstream f("/proc/net/route");
    if (!f) return "";
    std::string line;
    std::getline(f, line);  // header
    while (std::getline(f, line))
    {
        std::istringstream s(line);
        std::string iface, dest, gw, flags;
        if (!(s >> iface >> dest >> gw >> flags)) continue;
        unsigned long d = std::strtoul(dest.c_str(), nullptr, 16);
        unsigned long g = std::strtoul(gw.c_str(), nullptr, 16);
        unsigned long fl = std::strtoul(flags.c_str(), nullptr, 16);
        if (d == 0 && g != 0 && (fl & 0x2 /* RTF_GATEWAY */))
        {
            in_addr a{};
            a.s_addr = static_cast<in_addr_t>(g);  // the file holds it in network order already
            return to_text(a);
        }
    }
    return "";
}

// Every IPv4 default route of every table (Android keeps one table per network), the gateway of the one with the lowest
// priority, preferring one on the subnet of `local` (the address the system uses for the internet)
std::string from_netlink(const std::string& local)
{
    int s = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_ROUTE);
    if (s < 0) return "";
    struct
    {
        nlmsghdr h;
        rtmsg r;
    } req{};
    req.h.nlmsg_len = NLMSG_LENGTH(sizeof(rtmsg));
    req.h.nlmsg_type = RTM_GETROUTE;
    req.h.nlmsg_flags = NLM_F_REQUEST | NLM_F_DUMP;
    req.h.nlmsg_seq = 1;
    req.r.rtm_family = AF_INET;
    timeval tv{1, 0};
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    if (send(s, &req, req.h.nlmsg_len, 0) < 0)
    {
        close(s);
        return "";
    }
    std::string best, best_same;
    std::uint32_t best_prio = 0xffffffffu, best_same_prio = 0xffffffffu;
    const std::uint32_t lo = host_order(local);
    std::vector<char> buf(32768);
    bool done = false;
    while (!done)
    {
        ssize_t n = recv(s, buf.data(), buf.size(), 0);
        if (n <= 0) break;
        for (nlmsghdr* h = reinterpret_cast<nlmsghdr*>(buf.data()); NLMSG_OK(h, static_cast<unsigned>(n)); h = NLMSG_NEXT(h, n))
        {
            if (h->nlmsg_type == NLMSG_DONE || h->nlmsg_type == NLMSG_ERROR)
            {
                done = true;
                break;
            }
            if (h->nlmsg_type != RTM_NEWROUTE) continue;
            rtmsg* r = static_cast<rtmsg*>(NLMSG_DATA(h));
            if (r->rtm_family != AF_INET || r->rtm_dst_len != 0) continue;
            int len = static_cast<int>(RTM_PAYLOAD(h));
            in_addr gw{};
            bool has_gw = false;
            std::uint32_t prio = 0;
            for (rtattr* a = RTM_RTA(r); RTA_OK(a, len); a = RTA_NEXT(a, len))
            {
                if (a->rta_type == RTA_GATEWAY && RTA_PAYLOAD(a) >= 4)
                {
                    std::memcpy(&gw, RTA_DATA(a), 4);
                    has_gw = true;
                }
                else if (a->rta_type == RTA_PRIORITY && RTA_PAYLOAD(a) >= 4)
                    std::memcpy(&prio, RTA_DATA(a), 4);
            }
            if (!has_gw) continue;
            std::string g = to_text(gw);
            if (prio < best_prio || best.empty())
            {
                best = g;
                best_prio = prio;
            }
            if (lo && (ntohl(gw.s_addr) & 0xffffff00u) == (lo & 0xffffff00u) && (prio < best_same_prio || best_same.empty()))
            {
                best_same = g;
                best_same_prio = prio;
            }
        }
    }
    close(s);
    return best_same.empty() ? best : best_same;
}
#endif

#if defined(__APPLE__)
std::string from_sysctl()
{
    int mib[6] = {CTL_NET, PF_ROUTE, 0, AF_INET, UPNP_NET_RT_FLAGS, UPNP_RTF_GATEWAY};
    size_t needed = 0;
    if (sysctl(mib, 6, nullptr, &needed, nullptr, 0) < 0 || needed == 0) return "";
    std::vector<char> buf(needed + 1024);
    needed = buf.size();
    if (sysctl(mib, 6, buf.data(), &needed, nullptr, 0) < 0) return "";
    auto sa_space = [](size_t a) { return a > 0 ? (1 + ((a - 1) | (sizeof(std::uint32_t) - 1))) : sizeof(std::uint32_t); };
    for (char* p = buf.data(); p + sizeof(upnp_rt_msghdr) <= buf.data() + needed;)
    {
        auto* rt = reinterpret_cast<upnp_rt_msghdr*>(p);
        if (rt->rtm_msglen == 0) break;
        char* sa_p = p + sizeof(upnp_rt_msghdr);
        sockaddr* dst = nullptr;
        sockaddr* gw = nullptr;
        for (int bit = 0; bit < 8; ++bit)
        {
            if (!(rt->rtm_addrs & (1 << bit))) continue;
            auto* sa = reinterpret_cast<sockaddr*>(sa_p);
            if ((1 << bit) == UPNP_RTA_DST) dst = sa;
            if ((1 << bit) == UPNP_RTA_GATEWAY) gw = sa;
            sa_p += sa_space(sa->sa_len);
        }
        if (dst && gw && dst->sa_family == AF_INET && gw->sa_family == AF_INET &&
            reinterpret_cast<sockaddr_in*>(dst)->sin_addr.s_addr == 0)
            return to_text(reinterpret_cast<sockaddr_in*>(gw)->sin_addr);
        p += rt->rtm_msglen;
    }
    return "";
}
#endif
}  // namespace

void init_sockets()
{
#if defined(_WIN32)
    static std::once_flag once;
    std::call_once(once, [] {
        WSADATA wsa;
        WSAStartup(MAKEWORD(2, 2), &wsa);
    });
#endif
}

std::string default_gateway()
{
    init_sockets();
#if defined(_WIN32)
    MIB_IPFORWARDROW row{};
    in_addr probe{};
    inet_pton(AF_INET, "8.8.8.8", &probe);
    if (GetBestRoute(probe.s_addr, 0, &row) == NO_ERROR && row.dwForwardNextHop != 0)
    {
        in_addr a{};
        a.s_addr = row.dwForwardNextHop;
        return to_text(a);
    }
    return "";
#elif defined(__linux__)
    std::string g = from_proc_route();
    if (g.empty()) g = from_netlink(local_address_toward("8.8.8.8"));
    return g;
#elif defined(__APPLE__)
    return from_sysctl();
#else
    return "";
#endif
}

std::string local_address_toward(const std::string& to)
{
    init_sockets();
    sockaddr_in dst{};
    dst.sin_family = AF_INET;
    dst.sin_port = htons(9);
    if (inet_pton(AF_INET, to.c_str(), &dst.sin_addr) != 1) return "";
#if defined(_WIN32)
    SOCKET s = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (s == INVALID_SOCKET) return "";
#else
    int s = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (s < 0) return "";
#endif
    std::string out;
    if (connect(s, reinterpret_cast<sockaddr*>(&dst), sizeof dst) == 0)
    {
        sockaddr_in me{};
        socklen_t len = sizeof me;
        if (getsockname(s, reinterpret_cast<sockaddr*>(&me), &len) == 0 && me.sin_addr.s_addr != 0) out = to_text(me.sin_addr);
    }
#if defined(_WIN32)
    closesocket(s);
#else
    close(s);
#endif
    return out;
}

bool is_ipv4(const std::string& ip)
{
    in_addr a{};
    return !ip.empty() && inet_pton(AF_INET, ip.c_str(), &a) == 1;
}

bool is_private_ipv4(const std::string& ip)
{
    if (!is_ipv4(ip)) return false;
    std::uint32_t a = host_order(ip);
    auto in = [a](std::uint32_t net, int bits) { return (a >> (32 - bits)) == (net >> (32 - bits)); };
    return a == 0 || in(0x0A000000u, 8) || in(0xAC100000u, 12) || in(0xC0A80000u, 16) || in(0x64400000u, 10) ||
           in(0xA9FE0000u, 16) || in(0x7F000000u, 8);
}
}  // namespace upnp_net

// libnatpmp asks for the gateway only when initnatpmp() gets forcegw = 0; GMUPnP always passes it, but keep the name
// defined so natpmp.c links without its getgateway.c
extern "C" int getdefaultgateway(
#if defined(_WIN32)
    std::uint32_t* addr
#else
    in_addr_t* addr
#endif
)
{
    std::string g = upnp_net::default_gateway();
    in_addr a{};
    if (g.empty() || inet_pton(AF_INET, g.c_str(), &a) != 1) return -1;
    *addr = a.s_addr;
    return 0;
}
