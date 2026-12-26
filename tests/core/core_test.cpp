// GMUPnP core test: the router work of GMUPnP_native.cpp (built with GMUPNP_CORE_TEST) against the pretend router of
// tools/linux/router_sim.sh, without GameMaker. Run it as the player's device: router_sim.sh exec ./core_test <mode>
//   full     router up with a public WAN address (11.22.33.44): every way (IGD, PCP, NAT-PMP), real packets through
//   cgnat    router up with a CGNAT WAN address: double_nat must be reported
//   norouter miniupnpd stopped: clean NoRouter results, quickly
// Real traffic: "the internet" (namespace gmu_wan) sends UDP and TCP to the router's outside address and the test
// receives them on this device, through the mapping. It needs sudo for that (ip netns exec gmu_wan).
#include "GMUPnP_native.h"

#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <string>
#include <thread>
#include <vector>

using namespace gm_structs;
using namespace gm_enums;

namespace upnp_core_test
{
UpnpResult discover();
UpnpResult external_ip();
UpnpResult add_port(int protocol, int internal_port, int external_port, int lifetime, const std::string& description);
UpnpResult remove_port(int protocol, int external_port);
UpnpResult list_ports();
UpnpResult remove_all();
void renew_due();
void force_renew_now();
void on_event(std::function<void(const UpnpResult&)> f);
int mapping_count();
std::string description_of(const std::string& in);
}  // namespace upnp_core_test
namespace T = upnp_core_test;

static int g_pass = 0, g_fail = 0;
#define CHECK(cond, what)                                                                                              \
    do                                                                                                                 \
    {                                                                                                                  \
        if (cond) ++g_pass;                                                                                            \
        else                                                                                                           \
        {                                                                                                              \
            ++g_fail;                                                                                                  \
            std::printf("FAIL %s:%d %s\n", __FILE__, __LINE__, what);                                                  \
        }                                                                                                              \
    } while (0)

static const int TCP = static_cast<int>(UpnpProtocol::Tcp);
static const int UDP = static_cast<int>(UpnpProtocol::Udp);
static const char* WAN_NS = "gmu_wan";

static void show(const char* what, const UpnpResult& r)
{
    std::printf("  %-22s ok=%d err=%d type=%d ext=%s dnat=%d port=%d->%d life=%d count=%d %dms %s%s%s\n", what, r.success, r.error,
                r.router_type, r.external_ip.c_str(), r.double_nat, r.external_port, r.internal_port, r.lifetime, r.count,
                r.elapsed_ms, r.message.empty() ? "" : "msg='", r.message.c_str(), r.message.empty() ? "" : "'");
}

static void options(int types, int timeout_ms = 1500, bool auto_renew = true)
{
    UpnpOptions o{};
    o.router_types = types;
    o.timeout_ms = timeout_ms;
    o.auto_renew = auto_renew;
    CHECK(upnp_set_options(o) == 0, "upnp_set_options");
}

// "The internet" sends to ip:port; true when this device received it on local_port
static bool packet_through(int proto, const std::string& ip, int port, int local_port)
{
    int type = proto == TCP ? SOCK_STREAM : SOCK_DGRAM;
    int s = socket(AF_INET, type, 0);
    int one = 1;
    setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    sockaddr_in a{};
    a.sin_family = AF_INET;
    a.sin_port = htons(static_cast<uint16_t>(local_port));
    a.sin_addr.s_addr = htonl(INADDR_ANY);
    if (bind(s, reinterpret_cast<sockaddr*>(&a), sizeof a) != 0)
    {
        close(s);
        return false;
    }
    if (proto == TCP) listen(s, 1);
    timeval tv{2, 0};
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    std::string cmd = std::string("sudo -n ip netns exec ") + WAN_NS + " bash -c 'echo gmupnp-hello > /dev/" + (proto == TCP ? "tcp" : "udp") +
                      "/" + ip + "/" + std::to_string(port) + "' 2>/dev/null &";
    if (std::system(cmd.c_str()) != 0) std::printf("  (could not start the sender)\n");
    char buf[64] = {0};
    bool got = false;
    if (proto == TCP)
    {
        int c = accept(s, nullptr, nullptr);
        if (c >= 0)
        {
            setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
            got = recv(c, buf, sizeof buf - 1, 0) > 0 && std::strstr(buf, "gmupnp-hello");
            close(c);
        }
    }
    else
        got = recv(s, buf, sizeof buf - 1, 0) > 0 && std::strstr(buf, "gmupnp-hello");
    close(s);
    return got;
}

static bool listed(const UpnpResult& r, int proto, int ext, bool mine)
{
    for (const auto& m : r.mappings)
        if (m.protocol == proto && m.external_port == ext && m.mine == mine) return true;
    return false;
}

static void round_for(int types, int expect_type, const char* name, const std::string& wan_ip)
{
    std::printf("== %s\n", name);
    options(types);
    auto d = T::discover();
    show("discover", d);
    CHECK(d.success, "discover works");
    CHECK(d.router_type == expect_type, "router type");
    CHECK(d.router_address == "10.77.0.1", "router address");
    CHECK(d.local_address == "10.77.0.10", "local address");
    CHECK(d.external_ip == wan_ip, "external ip");
    CHECK(!d.double_nat, "not double NAT");
    if (expect_type == static_cast<int>(UpnpRouterType::Igd)) CHECK(d.router_name.find("GMUPnP Test Router") != std::string::npos, "router name");
    CHECK(upnp_get_state() == static_cast<int>(UpnpState::Ready), "state Ready");
    CHECK(upnp_get_router_address() == "10.77.0.1", "cached router address");

    auto ip = T::external_ip();
    show("external_ip", ip);
    CHECK(ip.success && ip.external_ip == wan_ip, "external ip request");

    // UDP 7777 -> 7777, real packet through
    auto a = T::add_port(UDP, 7777, 0, 0, "GMUPnP test <&> \"udp\"");
    show("add udp 7777", a);
    CHECK(a.success, "add udp");
    CHECK(a.external_port == 7777 && a.internal_port == 7777, "udp ports");
    CHECK(a.internal_client == "10.77.0.10", "internal client");
    CHECK(a.lifetime > 0, "udp lifetime");
    CHECK(packet_through(UDP, wan_ip, 7777, 7777), "UDP from the internet reaches the device");

    // TCP: external 17778 -> internal 7778 (a different outside port)
    auto b = T::add_port(TCP, 7778, 17778, 600, "GMUPnP test tcp");
    show("add tcp 17778->7778", b);
    CHECK(b.success && b.external_port == 17778 && b.internal_port == 7778, "add tcp");
    CHECK(b.lifetime > 0 && b.lifetime <= 600, "tcp lifetime");
    CHECK(packet_through(TCP, wan_ip, 17778, 7778), "TCP from the internet reaches the device");
    CHECK(T::mapping_count() == 2, "two mappings");

    auto l = T::list_ports();
    show("list", l);
    CHECK(l.success && l.count >= 2, "list has them");
    CHECK(listed(l, UDP, 7777, true) && listed(l, TCP, 17778, true), "both listed as mine");

    // the same mapping again: renewed in place, still one
    auto a2 = T::add_port(UDP, 7777, 0, 0, "GMUPnP test again");
    CHECK(a2.success && a2.external_port == 7777 && T::mapping_count() == 2, "add again keeps one mapping");

    // renewal: force it due and run it
    std::vector<UpnpResult> events;
    T::on_event([&](const UpnpResult& e) { events.push_back(e); });
    T::force_renew_now();
    T::renew_due();
    int renewed = 0;
    for (auto& e : events)
        if (e.kind == static_cast<int>(UpnpResultKind::Renewed) && e.success) ++renewed;
    std::printf("  renewed %d of %zu events\n", renewed, events.size());
    CHECK(renewed == 2, "both renewed");
    CHECK(packet_through(UDP, wan_ip, 7777, 7777), "UDP still through after renewal");

    // remove one, then the rest
    auto r = T::remove_port(UDP, 7777);
    show("remove udp 7777", r);
    CHECK(r.success, "remove udp");
    CHECK(!packet_through(UDP, wan_ip, 7777, 7777), "UDP no longer through");
    auto r2 = T::remove_port(UDP, 7777);
    show("remove again", r2);
    // IGD routers differ here (miniupnpd's nftables backend says yes to removing a missing mapping); PCP and NAT-PMP:
    // GMUPnP itself knows it is not one of the game's
    if (expect_type == static_cast<int>(UpnpRouterType::Igd)) CHECK(r2.success || r2.error == static_cast<int>(UpnpError::NotFound), "second remove: ok or NotFound");
    else CHECK(!r2.success && r2.error == static_cast<int>(UpnpError::NotFound), "second remove: NotFound");
    auto ra = T::remove_all();
    show("remove_all", ra);
    CHECK(ra.success && ra.count == 1 && T::mapping_count() == 0, "remove_all removed the tcp one");
    CHECK(!packet_through(TCP, wan_ip, 17778, 7778), "TCP no longer through");
    auto l2 = T::list_ports();
    CHECK(l2.success && !listed(l2, UDP, 7777, true) && !listed(l2, TCP, 17778, true), "list empty of ours");
    T::on_event(nullptr);
}

static void full(const std::string& wan_ip)
{
    round_for(1, static_cast<int>(UpnpRouterType::Igd), "UPnP IGD", wan_ip);
    round_for(2, static_cast<int>(UpnpRouterType::Pcp), "PCP", wan_ip);
    round_for(4, static_cast<int>(UpnpRouterType::NatPmp), "NAT-PMP", wan_ip);

    std::printf("== preference and edge cases\n");
    options(7);
    auto d = T::discover();
    show("discover all", d);
    CHECK(d.router_type == static_cast<int>(UpnpRouterType::Igd), "all three answer: IGD first");

    // IGD: a port taken by another device -> Conflict; 0 moves on to the next port
    {
        options(1);
        T::discover();
        // another LAN device (the host side, 10.77.0.2) takes UDP 9000 through internal_client
        UpnpOptions o{};
        o.router_types = 1;
        o.internal_client = std::string("10.77.0.2");
        upnp_set_options(o);
        auto other = T::add_port(UDP, 9000, 9000, 600, "someone else");
        show("other device 9000", other);
        CHECK(other.success && other.internal_client == "10.77.0.2", "mapping for another device (internal_client)");
        options(1);
        auto c = T::add_port(UDP, 9000, 9000, 600, "taken");
        show("named taken port", c);
        CHECK(!c.success && c.error == static_cast<int>(UpnpError::Conflict), "named taken port: Conflict");
        auto n = T::add_port(UDP, 9000, 0, 600, "next free");
        show("auto port", n);
        CHECK(n.success && n.external_port == 9001, "external 0: the next port");
        // not ours, but IGD can remove it
        auto rm = T::remove_port(UDP, 9000);
        CHECK(rm.success, "remove another device's mapping (IGD)");
        T::remove_all();
    }
    // PCP / NAT-PMP cannot map for another device
    {
        UpnpOptions o{};
        o.router_types = 2;
        o.internal_client = std::string("10.77.0.2");
        upnp_set_options(o);
        auto x = T::add_port(UDP, 9100, 0, 600, "x");
        show("pcp other device", x);
        CHECK(!x.success && x.error == static_cast<int>(UpnpError::InvalidArgument), "PCP refuses internal_client of another device");
    }
    // PCP: removing a mapping that is not ours
    {
        options(2);
        auto x = T::remove_port(UDP, 9999);
        CHECK(!x.success && x.error == static_cast<int>(UpnpError::NotFound), "PCP remove of a foreign port: NotFound");
    }
    // ports the router's rules forbid
    {
        options(1);
        // descriptions are cleaned
        CHECK(T::description_of("a<b>&c\"d'e") == "a b  c d e", "description cleaned");
        CHECK(T::description_of("") == "GMUPnP", "empty description");
        CHECK(T::description_of(std::string(200, 'x')).size() == 64, "description cut to 64");
    }
    // renewal of a short lease by the clock (IGD gives what it is asked; PCP in miniupnpd gives at least 120 s)
    {
        options(1);
        std::vector<UpnpResult> events;
        T::on_event([&](const UpnpResult& e) { events.push_back(e); });
        auto a = T::add_port(UDP, 7790, 0, 4, "short");
        show("igd lifetime 4", a);
        CHECK(a.success && a.lifetime == 4, "short lifetime granted");
        auto p = T::add_port(TCP, 7791, 0, 4, "short");
        CHECK(p.success, "second short one");
        for (int i = 0; i < 60 && events.empty(); ++i)
        {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
            T::renew_due();
        }
        CHECK(!events.empty() && events[0].kind == static_cast<int>(UpnpResultKind::Renewed) && events[0].success, "renewed by the clock");
        CHECK(T::mapping_count() == 2, "still two");
        T::remove_all();
        T::on_event(nullptr);
    }
}

static void norouter()
{
    std::printf("== no router\n");
    options(7, 800);
    auto t0 = std::chrono::steady_clock::now();
    auto d = T::discover();
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - t0).count();
    show("discover", d);
    CHECK(!d.success && d.error == static_cast<int>(UpnpError::NoRouter), "NoRouter");
    CHECK(!d.message.empty(), "NoRouter has words");
    CHECK(ms < 3000, "NoRouter comes quickly");
    CHECK(upnp_get_state() == static_cast<int>(UpnpState::NoRouter), "state NoRouter");
    auto a = T::add_port(UDP, 7777, 0, 0, "x");
    show("add", a);
    CHECK(!a.success && a.error == static_cast<int>(UpnpError::NoRouter), "add: NoRouter");
    auto l = T::list_ports();
    CHECK(!l.success && l.error == static_cast<int>(UpnpError::NoRouter), "list: NoRouter");
    auto ra = T::remove_all();
    CHECK(ra.success && ra.count == 0, "remove_all with nothing: ok, 0");
    // a wrong IGD URL
    UpnpOptions o{};
    o.router_types = 1;
    o.igd_url = std::string("http://10.77.0.1:5999/rootDesc.xml");
    upnp_set_options(o);
    auto u = T::discover();
    show("bad igd_url", u);
    CHECK(!u.success && u.error == static_cast<int>(UpnpError::NoRouter), "bad igd_url: NoRouter");
}

static void cgnat()
{
    std::printf("== CGNAT\n");
    for (int types : {1, 2, 4})
    {
        options(types);
        auto d = T::discover();
        show("discover", d);
        CHECK(d.success && d.external_ip == "100.64.12.34", "CGNAT external ip");
        CHECK(d.double_nat, "double NAT reported");
        CHECK(!d.message.empty(), "double NAT has words");
    }
}

static void args()
{
    std::printf("== arguments\n");
    UpnpOptions o{};
    o.timeout_ms = 5;
    CHECK(upnp_set_options(o) == static_cast<int>(UpnpError::InvalidArgument), "timeout too small");
    CHECK(!upnp_last_error().empty(), "last error set");
    o = UpnpOptions{};
    o.router_types = 9;
    CHECK(upnp_set_options(o) == static_cast<int>(UpnpError::InvalidArgument), "bad mask");
    o = UpnpOptions{};
    o.gateway = std::string("not an ip");
    CHECK(upnp_set_options(o) == static_cast<int>(UpnpError::InvalidArgument), "bad gateway");
    o = UpnpOptions{};
    o.igd_url = std::string("ftp://x");
    CHECK(upnp_set_options(o) == static_cast<int>(UpnpError::InvalidArgument), "bad url");
    CHECK(upnp_set_options(std::nullopt) == 0 && upnp_last_error().empty(), "default options");
    CHECK(upnp_get_state() == static_cast<int>(UpnpState::Idle), "Idle after options");
    CHECK(upnp_is_supported(), "supported");
    CHECK(upnp_get_version().find("GMUPnP 1.0.0") == 0, "version");
}

int main(int argc, char** argv)
{
    std::string mode = argc > 1 ? argv[1] : "full";
    std::printf("%s, mode %s\n", upnp_get_version().c_str(), mode.c_str());
    args();
    if (mode == "full") full("11.22.33.44");
    else if (mode == "cgnat") cgnat();
    else if (mode == "norouter") norouter();
    std::printf("checks: %d passed, %d failed\nRESULT=%s\n", g_pass, g_fail, g_fail ? "FAIL" : "PASS");
    return g_fail ? 1 : 0;
}
