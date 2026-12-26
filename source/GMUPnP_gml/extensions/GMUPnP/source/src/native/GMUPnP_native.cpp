// GMUPnP: the upnp_* functions on the native platforms (Windows, macOS, Linux, Android, iOS).
//
// Threads: the upnp_* functions run on the game's thread. They check their arguments, queue a job and return its
// number. One worker thread of ours runs the jobs in order (talking to a router blocks: an SSDP search waits for
// answers, a UPnP command is an HTTP request) and renews mappings when they are due. Results go back through
// GMFunction::call (thread-safe: ExtensionCore delivers them on the next frame on the game's thread).
// Data: G().mx guards the queue, the options, the listener and the copies the game reads (state, addresses). The
// router and the list of mappings belong to the worker alone. Each mapping keeps everything needed to renew or remove
// it, so it outlives a new search (upnp_set_options).
// Lifetime: G() is never destroyed: GMFunction handles must not be released after ExtensionCore's queue is gone at
// process exit. upnp_shutdown (the extension's final function) stops and joins the worker.
#include "GMUPnP_native.h"

#include "upnp_gateway.h"
#include "upnp_pcp.h"

#include <miniupnpc.h>
#if defined(__APPLE__)
#include <TargetConditionals.h>
#endif
#include <miniwget.h>
#include <upnpcommands.h>
#include <upnperrors.h>
#include <natpmp.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <functional>
#include <mutex>
#include <random>
#include <string>
#include <thread>
#include <vector>

#if defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#else
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/select.h>
#endif

using namespace gm_structs;
using namespace gm_enums;
using gm::wire::GMFunction;

namespace
{
constexpr const char* GMUPNP_VERSION = "1.0.0";
constexpr std::size_t MAX_PENDING = 64;
// Lifetime 0 means this. Phones are often stopped without running the final function, so there a port the game
// forgot is closed by the router 10 minutes later instead of an hour; it is renewed every 5 minutes while the game runs.
#if defined(__ANDROID__) || (defined(__APPLE__) && TARGET_OS_IPHONE)
constexpr int DEFAULT_LIFETIME = 600;
#else
constexpr int DEFAULT_LIFETIME = 3600;
#endif
constexpr int MAX_LIFETIME = 604800;      // a week: the most UPnP allows
constexpr int DEFAULT_TIMEOUT_MS = 2000;
constexpr int ROUTER_OP_MS = 3000;        // one PCP / NAT-PMP exchange
constexpr int SHUTDOWN_BUDGET_MS = 3000;  // removing our mappings at the end
constexpr int RETRY_RENEW_S = 30;
constexpr int MAX_LISTED = 1000;
constexpr int AUTO_PORT_TRIES = 9;        // the port itself + 8 more
constexpr std::size_t MAX_DESCRIPTION = 64;

using Clock = std::chrono::steady_clock;

int code(UpnpError e) { return static_cast<int>(e); }

struct Options
{
    int timeout_ms = DEFAULT_TIMEOUT_MS;
    int types = 7;
    std::string gateway, igd_url, multicast_if, internal_client;
    bool auto_renew = true;
};

// What the last search found (worker only)
struct Router
{
    UpnpRouterType type = UpnpRouterType::None;
    std::string control_url, service_type;  // IGD
    std::string name;                       // IGD friendlyName / modelName
    std::string address;                    // the router on the local network
    std::string local;                      // this device on that network
    std::string external_ip;
    bool igd_private_ip = false;            // the IGD itself reported a private outside address
    bool natpmp = false;                    // also answers NAT-PMP (used for the outside address with PCP)
};

// One mapping this game added (worker only)
struct Mapping
{
    UpnpRouterType type = UpnpRouterType::None;
    int protocol = 0;  // UpnpProtocol
    int external_port = 0, internal_port = 0;
    std::string client, description;
    int lifetime_asked = 0;   // what we ask for at each renewal
    int lifetime = 0;         // what the router gave last time (0 = permanent)
    std::string control_url, service_type, gateway, local;
    std::uint8_t nonce[12] = {0};
    Clock::time_point renew_at = Clock::time_point::max();
    Clock::time_point expires_at = Clock::time_point::max();
    int fails = 0;
};

struct Job
{
    int id = 0;
    UpnpResultKind kind = UpnpResultKind::Discover;
    GMFunction cb;
    std::function<void(UpnpResult&)> run;
};

struct Globals
{
    std::mutex mx;
    std::condition_variable cv;
    std::deque<Job> jobs;
    bool running_job = false;
    bool stop = false;
    bool reset_router = false;
    std::thread worker;
    int next_id = 0;
    Options opts;
    GMFunction listener;
    std::string last_error;
    // copies for the game's thread
    int state = static_cast<int>(UpnpState::Idle);
    int router_type = 0;
    std::string external_ip, local_address, router_address;
    int mapping_count = 0;

    // worker only
    Router router;
    std::vector<Mapping> maps;
    std::mt19937 rng{std::random_device{}()};
};

Globals& G()
{
    static Globals* g = new Globals();  // never destroyed (see the top of the file)
    return *g;
}

// ---------------------------------------------------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------------------------------------------------

void set_error(const std::string& m)
{
    std::lock_guard<std::mutex> lk(G().mx);
    G().last_error = m;
}

int fail(UpnpError e, const std::string& m)
{
    set_error(m);
    return code(e);
}

const char* proto_name(int p) { return p == static_cast<int>(UpnpProtocol::Tcp) ? "TCP" : "UDP"; }

std::string port_text(int p) { return std::to_string(p); }

std::int32_t ms_since(Clock::time_point t0)
{
    return static_cast<std::int32_t>(std::chrono::duration_cast<std::chrono::milliseconds>(Clock::now() - t0).count());
}

UpnpResult blank_result(UpnpResultKind kind, int request)
{
    UpnpResult r{};
    r.kind = static_cast<std::int32_t>(kind);
    r.request = request;
    r.success = false;
    r.error = 0;
    r.router_type = 0;
    r.double_nat = false;
    r.protocol = 0;
    r.external_port = 0;
    r.internal_port = 0;
    r.lifetime = 0;
    r.count = 0;
    r.elapsed_ms = 0;
    return r;
}

void set_fail(UpnpResult& r, UpnpError e, const std::string& m)
{
    r.error = code(e);
    r.message = m;
}

// Text the router shows in its list: printable ASCII without XML's special characters (miniupnpc sends it as it is
// inside the SOAP request), at most MAX_DESCRIPTION characters
std::string clean_description(std::string_view in)
{
    std::string out;
    for (unsigned char c : in)
    {
        if (out.size() >= MAX_DESCRIPTION) break;
        if (c < 0x20 || c >= 0x7f || c == '<' || c == '>' || c == '&' || c == '"' || c == '\'') c = ' ';
        out.push_back(static_cast<char>(c));
    }
    while (!out.empty() && out.back() == ' ') out.pop_back();
    while (!out.empty() && out.front() == ' ') out.erase(out.begin());
    return out.empty() ? "GMUPnP" : out;
}

std::string host_of_url(const std::string& url)
{
    auto p = url.find("://");
    std::string rest = p == std::string::npos ? url : url.substr(p + 3);
    if (!rest.empty() && rest[0] == '[')
    {
        auto e = rest.find(']');
        return e == std::string::npos ? rest : rest.substr(1, e - 1);
    }
    auto e = rest.find_first_of(":/");
    return e == std::string::npos ? rest : rest.substr(0, e);
}

std::string xml_tag(const std::string& xml, const char* tag)
{
    std::string open = std::string("<") + tag + ">";
    auto a = xml.find(open);
    if (a == std::string::npos) return "";
    a += open.size();
    auto b = xml.find("</", a);
    if (b == std::string::npos || b - a > 256) return "";
    return xml.substr(a, b - a);
}

void fill_router(UpnpResult& r, const Router& rt)
{
    r.router_type = static_cast<std::int32_t>(rt.type);
    r.router_name = rt.name;
    r.router_address = rt.address;
    r.local_address = rt.local;
    r.external_ip = rt.external_ip;
    r.double_nat = rt.igd_private_ip || (!rt.external_ip.empty() && upnp_net::is_private_ipv4(rt.external_ip));
}

void publish()
{
    Globals& g = G();
    std::lock_guard<std::mutex> lk(g.mx);
    g.router_type = static_cast<int>(g.router.type);
    g.external_ip = g.router.external_ip;
    g.local_address = g.router.local;
    g.router_address = g.router.address;
    g.mapping_count = static_cast<int>(g.maps.size());
}

void set_state(UpnpState s)
{
    std::lock_guard<std::mutex> lk(G().mx);
    G().state = static_cast<int>(s);
}

Options options_copy()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().opts;
}

#ifdef GMUPNP_CORE_TEST
std::function<void(const UpnpResult&)> g_test_listener;  // tests/core: listener events without GameMaker
#endif

void emit_listener(const UpnpResult& r)
{
#ifdef GMUPNP_CORE_TEST
    if (g_test_listener)
    {
        g_test_listener(r);
        return;
    }
#endif
    GMFunction cb;
    {
        std::lock_guard<std::mutex> lk(G().mx);
        cb = G().listener;
    }
    if (cb) cb.call(r);
}

// ---------------------------------------------------------------------------------------------------------------------
// NAT-PMP (libnatpmp), with our own deadline instead of its 9 retries (over a minute)
// ---------------------------------------------------------------------------------------------------------------------

constexpr int NATPMP_NO_ANSWER = -1000;

int natpmp_exchange(const std::string& gateway, const std::function<int(natpmp_t*)>& send_request, natpmpresp_t& resp, int timeout_ms)
{
    in_addr gw{};
    if (inet_pton(AF_INET, gateway.c_str(), &gw) != 1) return NATPMP_ERR_INVALIDARGS;
    natpmp_t n;
    int r = initnatpmp(&n, 1, gw.s_addr);
    if (r < 0) return r;
    r = send_request(&n);
    if (r < 0)
    {
        closenatpmp(&n);
        return r;
    }
    const auto deadline = Clock::now() + std::chrono::milliseconds(timeout_ms);
    do
    {
        fd_set fds;
        FD_ZERO(&fds);
#if defined(_WIN32)
        FD_SET(static_cast<SOCKET>(n.s), &fds);
#else
        FD_SET(n.s, &fds);
#endif
        timeval tv{};
        getnatpmprequesttimeout(&n, &tv);
        auto left = std::chrono::duration_cast<std::chrono::microseconds>(deadline - Clock::now()).count();
        if (left <= 0) break;
        long long want = static_cast<long long>(tv.tv_sec) * 1000000 + tv.tv_usec;
        if (want > left || want < 0) want = left;
        if (want < 1000) want = 1000;
        tv.tv_sec = static_cast<long>(want / 1000000);
        tv.tv_usec = static_cast<long>(want % 1000000);
        select(n.s + 1, &fds, nullptr, nullptr, &tv);
        r = readnatpmpresponseorretry(&n, &resp);
    } while (r == NATPMP_TRYAGAIN && Clock::now() < deadline);
    closenatpmp(&n);
    if (r == NATPMP_TRYAGAIN) return NATPMP_NO_ANSWER;
    // A router that only speaks PCP answers NAT-PMP with "unsupported version"
    return r;
}

std::string natpmp_words(int r)
{
    if (r == NATPMP_NO_ANSWER) return "no NAT-PMP answer";
    return strnatpmperr(r);
}

UpnpError natpmp_error(int r)
{
    switch (r)
    {
    case NATPMP_ERR_NOTAUTHORIZED:
    case NATPMP_ERR_OUTOFRESOURCES:
    case NATPMP_ERR_UNSUPPORTEDOPCODE:
        return UpnpError::Refused;
    case NATPMP_NO_ANSWER:
        return UpnpError::Timeout;
    default:
        return UpnpError::Failed;
    }
}

// ---------------------------------------------------------------------------------------------------------------------
// UPnP IGD (miniupnpc)
// ---------------------------------------------------------------------------------------------------------------------

UpnpError igd_error(int rc)
{
    switch (rc)
    {
    case 718:  // ConflictInMappingEntry
    case 729:  // ConflictWithOtherMechanisms
        return UpnpError::Conflict;
    case 714:  // NoSuchEntryInArray
        return UpnpError::NotFound;
    case UPNPCOMMAND_HTTP_ERROR:
        return UpnpError::Timeout;
    case UPNPCOMMAND_INVALID_ARGS:
        return UpnpError::InvalidArgument;
    case UPNPCOMMAND_UNKNOWN_ERROR:
    case UPNPCOMMAND_INVALID_RESPONSE:
    case UPNPCOMMAND_MEM_ALLOC_ERROR:
        return UpnpError::Failed;
    default:
        return rc > 0 ? UpnpError::Refused : UpnpError::Failed;
    }
}

std::string igd_words(int rc)
{
    const char* s = strupnperror(rc);
    std::string w = s ? s : "error";
    if (rc > 0) return "the router refused (UPnP " + std::to_string(rc) + " " + w + ")";
    if (rc == UPNPCOMMAND_HTTP_ERROR) return "the router did not answer the UPnP request";
    return "UPnP request failed (" + w + ")";
}

std::string igd_external_ip(const Router& rt, int& rc)
{
    char ip[64] = {0};
    rc = UPNP_GetExternalIPAddress(rt.control_url.c_str(), rt.service_type.c_str(), ip);
    return rc == UPNPCOMMAND_SUCCESS ? std::string(ip) : std::string();
}

// The router's name from its description ("" if it gives none)
std::string igd_name(const char* desc_url)
{
    if (!desc_url || !*desc_url) return "";
    int size = 0, status = 0;
    char* body = static_cast<char*>(miniwget(desc_url, &size, 0, &status));
    if (!body) return "";
    std::string xml(body, size > 0 ? static_cast<std::size_t>(size) : 0);
    std::free(body);
    std::string name = xml_tag(xml, "friendlyName");
    std::string model = xml_tag(xml, "modelName");
    if (!model.empty() && model != name) name = name.empty() ? model : name + " (" + model + ")";
    return name;
}

// ---------------------------------------------------------------------------------------------------------------------
// The search
// ---------------------------------------------------------------------------------------------------------------------

struct IgdFound
{
    bool found = false;
    int status = 0;
    std::string control_url, service_type, name, address, local, wan;
    std::string note;
};

IgdFound search_igd(const Options& o)
{
    IgdFound f;
    UPNPUrls urls;
    IGDdatas data;
    std::memset(&urls, 0, sizeof urls);
    std::memset(&data, 0, sizeof data);
    char lan[64] = {0}, wan[64] = {0};
    int status = 0;
    if (!o.igd_url.empty())
    {
        status = UPNP_GetIGDFromUrl(o.igd_url.c_str(), &urls, &data, lan, sizeof lan) ? UPNP_CONNECTED_IGD : UPNP_NO_IGD;
        if (status == UPNP_NO_IGD) f.note = "no UPnP router description at " + o.igd_url;
    }
    else
    {
        // Every kind of router at once, then one wait of timeout_ms (upnpDiscover asks one kind after the other and
        // waits for each, four times as long when nothing answers)
        static const char* const kinds[] = {"urn:schemas-upnp-org:device:InternetGatewayDevice:1",
                                            "urn:schemas-upnp-org:device:InternetGatewayDevice:2",
                                            "urn:schemas-upnp-org:service:WANIPConnection:1",
                                            "urn:schemas-upnp-org:service:WANPPPConnection:1", nullptr};
        int err = 0;
        UPNPDev* devs = upnpDiscoverDevices(kinds, o.timeout_ms, o.multicast_if.empty() ? nullptr : o.multicast_if.c_str(), nullptr,
                                            UPNP_LOCAL_PORT_ANY, 0, 2, &err, 1);
        if (!devs)
        {
            f.note = err == UPNPDISCOVER_SUCCESS ? "no UPnP router answered the search" : "the UPnP search could not be sent";
            return f;
        }
        status = UPNP_GetValidIGD(devs, &urls, &data, lan, sizeof lan, wan, sizeof wan);
        freeUPNPDevlist(devs);
        if (status == UPNP_NO_IGD) f.note = "UPnP devices answered, but none is a router (IGD)";
    }
    if (status == UPNP_UNKNOWN_DEVICE) f.note = "a UPnP device answered, but it is not a router (IGD)";
    if (status == UPNP_CONNECTED_IGD || status == UPNP_PRIVATEIP_IGD || status == UPNP_DISCONNECTED_IGD)
    {
        f.found = urls.controlURL && *urls.controlURL && data.first.servicetype[0];
        if (f.found)
        {
            f.status = status;
            f.control_url = urls.controlURL;
            f.service_type = data.first.servicetype;
            f.address = host_of_url(urls.controlURL);
            f.local = lan;
            f.wan = wan;
            f.name = igd_name(urls.rootdescURL);
        }
    }
    if (status != UPNP_NO_IGD) FreeUPNPUrls(&urls);
    return f;
}

struct PmpFound
{
    std::string gateway, local;
    bool pcp = false, natpmp = false;
    std::string external_ip;
    std::string note;
};

PmpFound search_pmp(const Options& o)
{
    PmpFound f;
    f.gateway = o.gateway.empty() ? upnp_net::default_gateway() : o.gateway;
    if (f.gateway.empty())
    {
        f.note = "no default gateway";
        return f;
    }
    f.local = upnp_net::local_address_toward(f.gateway);
    int each = std::max(250, o.timeout_ms / 2);
    if (o.types & static_cast<int>(UpnpRouterTypeMask::Pcp))
    {
        upnp_pcp::Answer a = upnp_pcp::announce(f.gateway, f.local, each);
        f.pcp = a.status == upnp_pcp::Status::Ok;
        if (!f.pcp) f.note = a.message;
    }
    if (o.types & static_cast<int>(UpnpRouterTypeMask::NatPmp))
    {
        natpmpresp_t resp{};
        int r = natpmp_exchange(f.gateway, [](natpmp_t* n) { return sendpublicaddressrequest(n); }, resp, each);
        if (r >= 0 && resp.type == NATPMP_RESPTYPE_PUBLICADDRESS)
        {
            f.natpmp = true;
            char buf[INET_ADDRSTRLEN] = {0};
            inet_ntop(AF_INET, &resp.pnu.publicaddress.addr, buf, sizeof buf);
            f.external_ip = buf;
        }
        else if (!f.pcp)
            f.note = f.note.empty() ? natpmp_words(r) : f.note + "; " + natpmp_words(r);
    }
    return f;
}

// PCP has no "what is my address" request: a short UDP mapping of the discard port shows it (then it is removed)
std::string pcp_probe_external_ip(const Router& rt, std::string& why)
{
    std::uint8_t nonce[12];
    for (auto& b : nonce) b = static_cast<std::uint8_t>(G().rng() & 0xff);
    upnp_pcp::Answer a = upnp_pcp::map(rt.address, rt.local, nonce, 17, 9, 0, 60, ROUTER_OP_MS);
    if (a.status != upnp_pcp::Status::Ok)
    {
        why = a.message;
        return "";
    }
    upnp_pcp::map(rt.address, rt.local, nonce, 17, 9, 0, 0, ROUTER_OP_MS);
    return a.external_ip;
}

bool do_discover(UpnpResult& r)
{
    Globals& g = G();
    set_state(UpnpState::Discovering);
    Options o = options_copy();
    g.router = Router{};

    // Both searches at once: the SSDP search waits timeout_ms for answers anyway
    PmpFound pmp;
    bool want_pmp = (o.types & (static_cast<int>(UpnpRouterTypeMask::Pcp) | static_cast<int>(UpnpRouterTypeMask::NatPmp))) != 0;
    std::thread pmp_thread;
    if (want_pmp) pmp_thread = std::thread([&] { pmp = search_pmp(o); });
    IgdFound igd;
    if (o.types & static_cast<int>(UpnpRouterTypeMask::Igd)) igd = search_igd(o);
    if (pmp_thread.joinable()) pmp_thread.join();

    Router& rt = g.router;
    if (igd.found)
    {
        rt.type = UpnpRouterType::Igd;
        rt.control_url = igd.control_url;
        rt.service_type = igd.service_type;
        rt.name = igd.name;
        rt.address = igd.address;
        rt.local = igd.local;
        rt.igd_private_ip = igd.status == UPNP_PRIVATEIP_IGD;
        int rc = 0;
        rt.external_ip = igd_external_ip(rt, rc);
        if (rt.external_ip.empty()) rt.external_ip = igd.wan;
        if (rt.external_ip.empty() && pmp.natpmp) rt.external_ip = pmp.external_ip;
    }
    else if (pmp.pcp || pmp.natpmp)
    {
        rt.type = pmp.pcp ? UpnpRouterType::Pcp : UpnpRouterType::NatPmp;
        rt.address = pmp.gateway;
        rt.local = pmp.local;
        rt.natpmp = pmp.natpmp;
        rt.external_ip = pmp.external_ip;
        if (rt.external_ip.empty() && rt.type == UpnpRouterType::Pcp)
        {
            std::string why;
            rt.external_ip = pcp_probe_external_ip(rt, why);
        }
    }
    if (!o.internal_client.empty() && rt.type != UpnpRouterType::None) rt.local = rt.local.empty() ? o.internal_client : rt.local;
    publish();
    fill_router(r, rt);
    if (rt.type == UpnpRouterType::None)
    {
        set_state(UpnpState::NoRouter);
        std::string why;
        if (o.types & static_cast<int>(UpnpRouterTypeMask::Igd)) why = igd.note;
        if (want_pmp && !pmp.note.empty()) why += (why.empty() ? "" : "; ") + std::string("PCP / NAT-PMP: ") + pmp.note;
        set_fail(r, UpnpError::NoRouter, "no router found that opens ports (UPnP, PCP and NAT-PMP may be switched off)" +
                                            (why.empty() ? std::string() : ": " + why));
        return false;
    }
    set_state(UpnpState::Ready);
    if (igd.found && igd.status == UPNP_DISCONNECTED_IGD) r.message = "the router says its internet connection is down";
    else if (r.double_nat) r.message = "the router's outside address is private: another NAT is in front of it (CGNAT or a second router)";
    return true;
}

bool ensure_router(UpnpResult& r)
{
    Globals& g = G();
    bool reset;
    {
        std::lock_guard<std::mutex> lk(g.mx);
        reset = g.reset_router;
        g.reset_router = false;
    }
    if (reset) g.router = Router{};
    if (g.router.type != UpnpRouterType::None)
    {
        fill_router(r, g.router);
        return true;
    }
    return do_discover(r);
}

// ---------------------------------------------------------------------------------------------------------------------
// Mappings
// ---------------------------------------------------------------------------------------------------------------------

Mapping* find_map(int protocol, int external_port)
{
    for (auto& m : G().maps)
        if (m.protocol == protocol && m.external_port == external_port) return &m;
    return nullptr;
}

void schedule(Mapping& m, bool auto_renew)
{
    auto now = Clock::now();
    if (m.lifetime <= 0)
    {
        m.renew_at = Clock::time_point::max();
        m.expires_at = Clock::time_point::max();
        return;
    }
    m.expires_at = now + std::chrono::seconds(m.lifetime);
    int half = std::max(m.lifetime / 2, std::min(30, m.lifetime - 1));
    m.renew_at = auto_renew ? now + std::chrono::seconds(std::max(1, half)) : Clock::time_point::max();
}

// Asks the router for the mapping m (new or renewed). On success m.external_port / m.lifetime are what the router gave.
// Returns Ok or the error, with words in `why`
UpnpError request_mapping(Mapping& m, std::string& why, int timeout_ms)
{
    switch (m.type)
    {
    case UpnpRouterType::Igd:
    {
        std::string lease = std::to_string(m.lifetime_asked);
        int rc = UPNP_AddPortMapping(m.control_url.c_str(), m.service_type.c_str(), port_text(m.external_port).c_str(),
                                     port_text(m.internal_port).c_str(), m.client.c_str(), m.description.c_str(),
                                     proto_name(m.protocol), nullptr, lease.c_str());
        if (rc == 725 && m.lifetime_asked != 0)
        {
            // OnlyPermanentLeasesSupported: such a mapping stays until it is removed (GMUPnP does at the end)
            m.lifetime_asked = 0;
            rc = UPNP_AddPortMapping(m.control_url.c_str(), m.service_type.c_str(), port_text(m.external_port).c_str(),
                                     port_text(m.internal_port).c_str(), m.client.c_str(), m.description.c_str(),
                                     proto_name(m.protocol), nullptr, "0");
        }
        if (rc != UPNPCOMMAND_SUCCESS)
        {
            why = igd_words(rc);
            return igd_error(rc);
        }
        m.lifetime = m.lifetime_asked;
        return UpnpError::Ok;
    }
    case UpnpRouterType::Pcp:
    {
        upnp_pcp::Answer a = upnp_pcp::map(m.gateway, m.local, m.nonce, m.protocol == static_cast<int>(UpnpProtocol::Tcp) ? 6 : 17,
                                           static_cast<std::uint16_t>(m.internal_port), static_cast<std::uint16_t>(m.external_port),
                                           static_cast<std::uint32_t>(m.lifetime_asked), timeout_ms);
        if (a.status != upnp_pcp::Status::Ok)
        {
            why = a.message;
            if (a.status == upnp_pcp::Status::NoAnswer) return UpnpError::Timeout;
            if (a.status == upnp_pcp::Status::RouterError)
                return a.result_code == 11 ? UpnpError::Conflict : UpnpError::Refused;  // 11: CANNOT_PROVIDE_EXTERNAL
            return UpnpError::Failed;
        }
        m.external_port = a.external_port;
        m.lifetime = static_cast<int>(a.lifetime);
        return UpnpError::Ok;
    }
    case UpnpRouterType::NatPmp:
    {
        natpmpresp_t resp{};
        int proto = m.protocol == static_cast<int>(UpnpProtocol::Tcp) ? NATPMP_PROTOCOL_TCP : NATPMP_PROTOCOL_UDP;
        const Mapping& mm = m;
        int r = natpmp_exchange(m.gateway, [&](natpmp_t* n) {
            return sendnewportmappingrequest(n, proto, static_cast<uint16_t>(mm.internal_port), static_cast<uint16_t>(mm.external_port),
                                             static_cast<uint32_t>(mm.lifetime_asked));
        }, resp, timeout_ms);
        if (r < 0)
        {
            why = "the router refused (NAT-PMP: " + natpmp_words(r) + ")";
            if (r == NATPMP_NO_ANSWER) why = "the router did not answer (NAT-PMP)";
            return natpmp_error(r);
        }
        m.external_port = resp.pnu.newportmapping.mappedpublicport;
        m.lifetime = static_cast<int>(resp.pnu.newportmapping.lifetime);
        return UpnpError::Ok;
    }
    default:
        why = "no router";
        return UpnpError::NoRouter;
    }
}

UpnpError delete_mapping(const Mapping& m, std::string& why, int timeout_ms)
{
    switch (m.type)
    {
    case UpnpRouterType::Igd:
    {
        int rc = UPNP_DeletePortMapping(m.control_url.c_str(), m.service_type.c_str(), port_text(m.external_port).c_str(),
                                        proto_name(m.protocol), nullptr);
        if (rc != UPNPCOMMAND_SUCCESS)
        {
            why = igd_words(rc);
            return igd_error(rc);
        }
        return UpnpError::Ok;
    }
    case UpnpRouterType::Pcp:
    {
        upnp_pcp::Answer a = upnp_pcp::map(m.gateway, m.local, m.nonce, m.protocol == static_cast<int>(UpnpProtocol::Tcp) ? 6 : 17,
                                           static_cast<std::uint16_t>(m.internal_port), 0, 0, timeout_ms);
        if (a.status != upnp_pcp::Status::Ok)
        {
            why = a.message;
            return a.status == upnp_pcp::Status::NoAnswer ? UpnpError::Timeout : UpnpError::Refused;
        }
        return UpnpError::Ok;
    }
    case UpnpRouterType::NatPmp:
    {
        natpmpresp_t resp{};
        int proto = m.protocol == static_cast<int>(UpnpProtocol::Tcp) ? NATPMP_PROTOCOL_TCP : NATPMP_PROTOCOL_UDP;
        int r = natpmp_exchange(m.gateway, [&](natpmp_t* n) {
            return sendnewportmappingrequest(n, proto, static_cast<uint16_t>(m.internal_port), 0, 0);
        }, resp, timeout_ms);
        if (r < 0)
        {
            why = "NAT-PMP: " + natpmp_words(r);
            return natpmp_error(r);
        }
        return UpnpError::Ok;
    }
    default:
        why = "no router";
        return UpnpError::NoRouter;
    }
}

void fill_mapping(UpnpResult& r, const Mapping& m)
{
    r.protocol = m.protocol;
    r.external_port = m.external_port;
    r.internal_port = m.internal_port;
    r.internal_client = m.client;
    r.description = m.description;
    r.lifetime = m.lifetime;
}

void remove_from_list(int protocol, int external_port)
{
    auto& v = G().maps;
    v.erase(std::remove_if(v.begin(), v.end(), [&](const Mapping& m) { return m.protocol == protocol && m.external_port == external_port; }),
            v.end());
}

void do_add_port(UpnpResult& r, int protocol, int internal_port, int external_port, int lifetime, const std::string& description)
{
    Globals& g = G();
    r.protocol = protocol;
    r.internal_port = internal_port;
    r.external_port = external_port;
    r.description = description;
    if (!ensure_router(r)) return;
    Options o = options_copy();
    const Router& rt = g.router;
    std::string client = o.internal_client.empty() ? rt.local : o.internal_client;
    if (client.empty())
    {
        set_fail(r, UpnpError::Failed, "this device's address on the router's network is not known");
        return;
    }
    if (rt.type != UpnpRouterType::Igd && client != rt.local)
    {
        set_fail(r, UpnpError::InvalidArgument, "PCP and NAT-PMP routers forward only to the device that asks (internal_client " + client +
                                                    " is not this device, " + rt.local + ")");
        return;
    }
    r.internal_client = client;
    std::vector<int> tries;
    if (external_port > 0) tries.push_back(external_port);
    else
        for (int i = 0; i < AUTO_PORT_TRIES && internal_port + i <= 65535; ++i) tries.push_back(internal_port + i);

    std::string why;
    UpnpError last = UpnpError::Failed;
    for (int port : tries)
    {
        Mapping m;
        if (Mapping* old = find_map(protocol, port)) m = *old;  // the same mapping again: renew it in place (same nonce)
        else
            for (auto& b : m.nonce) b = static_cast<std::uint8_t>(g.rng() & 0xff);
        m.type = rt.type;
        m.protocol = protocol;
        m.external_port = port;
        m.internal_port = internal_port;
        m.client = client;
        m.description = description;
        m.lifetime_asked = lifetime;
        m.control_url = rt.control_url;
        m.service_type = rt.service_type;
        m.gateway = rt.address;
        m.local = rt.local;
        m.fails = 0;
        last = request_mapping(m, why, ROUTER_OP_MS);
        if (last == UpnpError::Ok)
        {
            schedule(m, o.auto_renew);
            remove_from_list(protocol, port);
            remove_from_list(protocol, m.external_port);
            g.maps.push_back(m);
            fill_mapping(r, m);
            publish();
            r.error = 0;
            if (m.lifetime == 0) r.message = "this router keeps mappings until they are removed (GMUPnP removes it when the game ends)";
            if (external_port > 0 && m.external_port != external_port)
                r.message = "the router gave port " + std::to_string(m.external_port) + " instead of " + std::to_string(external_port);
            return;
        }
        if (last != UpnpError::Conflict || external_port > 0) break;  // only a taken port is worth another try
    }
    if (last == UpnpError::Conflict && external_port == 0)
        why = "ports " + std::to_string(tries.front()) + "-" + std::to_string(tries.back()) + " are taken by another device (" + why + ")";
    else if (last == UpnpError::Conflict)
        why = "port " + std::to_string(external_port) + " is taken by another device (" + why + ")";
    set_fail(r, last, why);
}

void do_remove_port(UpnpResult& r, int protocol, int external_port)
{
    Globals& g = G();
    r.protocol = protocol;
    r.external_port = external_port;
    if (!ensure_router(r)) return;
    std::string why;
    Mapping* mine = find_map(protocol, external_port);
    if (mine)
    {
        fill_mapping(r, *mine);
        UpnpError e = delete_mapping(*mine, why, ROUTER_OP_MS);
        if (e == UpnpError::Ok || e == UpnpError::NotFound)
        {
            remove_from_list(protocol, external_port);
            publish();
            if (e == UpnpError::NotFound) set_fail(r, e, "the router no longer had it: " + why);
            return;
        }
        set_fail(r, e, why);
        return;
    }
    if (g.router.type != UpnpRouterType::Igd)
    {
        set_fail(r, UpnpError::NotFound, "no mapping of this game on that port (PCP and NAT-PMP routers can only remove mappings the game made)");
        return;
    }
    Mapping m;
    m.type = UpnpRouterType::Igd;
    m.protocol = protocol;
    m.external_port = external_port;
    m.control_url = g.router.control_url;
    m.service_type = g.router.service_type;
    UpnpError e = delete_mapping(m, why, ROUTER_OP_MS);
    if (e != UpnpError::Ok) set_fail(r, e, e == UpnpError::NotFound ? "the router has no mapping on that port" : why);
}

void do_list_ports(UpnpResult& r)
{
    Globals& g = G();
    if (!ensure_router(r)) return;
    auto now = Clock::now();
    auto left_of = [&](const Mapping& m) {
        if (m.lifetime <= 0 || m.expires_at == Clock::time_point::max()) return 0;
        auto s = std::chrono::duration_cast<std::chrono::seconds>(m.expires_at - now).count();
        return static_cast<int>(std::max<long long>(s, 1));
    };
    if (g.router.type == UpnpRouterType::Igd)
    {
        for (int i = 0; i < MAX_LISTED; ++i)
        {
            char ext[8] = {0}, client[64] = {0}, in[8] = {0}, proto[8] = {0}, desc[96] = {0}, enabled[8] = {0}, rhost[64] = {0},
                 duration[16] = {0};
            int rc = UPNP_GetGenericPortMappingEntry(g.router.control_url.c_str(), g.router.service_type.c_str(), std::to_string(i).c_str(),
                                                     ext, client, in, proto, desc, enabled, rhost, duration);
            if (rc != UPNPCOMMAND_SUCCESS)
            {
                // 713 SpecifiedArrayIndexInvalid (or 714 on some routers) ends the list
                if (i == 0 && rc != 713 && rc != 714) set_fail(r, igd_error(rc), igd_words(rc));
                break;
            }
            UpnpMapping m{};
            m.protocol = std::strcmp(proto, "TCP") == 0 ? static_cast<std::int32_t>(UpnpProtocol::Tcp) : static_cast<std::int32_t>(UpnpProtocol::Udp);
            m.external_port = std::atoi(ext);
            m.internal_port = std::atoi(in);
            m.internal_client = client;
            m.description = desc;
            m.lifetime = std::atoi(duration);
            m.enabled = std::strcmp(enabled, "0") != 0;
            m.mine = find_map(m.protocol, m.external_port) != nullptr;
            r.mappings.push_back(m);
        }
    }
    else
    {
        for (const Mapping& mm : g.maps)
        {
            UpnpMapping m{};
            m.protocol = mm.protocol;
            m.external_port = mm.external_port;
            m.internal_port = mm.internal_port;
            m.internal_client = mm.client;
            m.description = mm.description;
            m.lifetime = left_of(mm);
            m.enabled = true;
            m.mine = true;
            r.mappings.push_back(m);
        }
    }
    r.count = static_cast<std::int32_t>(r.mappings.size());
}

// Removes every mapping of ours; returns how many went. Gives up on the rest after budget_ms (0 = no limit)
int remove_all(std::string& why, UpnpError& last, int budget_ms)
{
    Globals& g = G();
    auto t0 = Clock::now();
    int removed = 0;
    last = UpnpError::Ok;
    std::vector<Mapping> keep;
    for (const Mapping& m : g.maps)
    {
        if (budget_ms > 0 && ms_since(t0) >= budget_ms)
        {
            keep.push_back(m);
            last = UpnpError::Timeout;
            why = "stopped before the end: the router was slow";
            continue;
        }
        int left = budget_ms > 0 ? std::max(250, budget_ms - ms_since(t0)) : ROUTER_OP_MS;
        std::string w;
        UpnpError e = delete_mapping(m, w, std::min(left, ROUTER_OP_MS));
        if (e == UpnpError::Ok || e == UpnpError::NotFound) ++removed;
        else
        {
            keep.push_back(m);
            last = e;
            why = w;
        }
    }
    g.maps = keep;
    publish();
    return removed;
}

void do_remove_all(UpnpResult& r)
{
    Globals& g = G();
    fill_router(r, g.router);
    std::string why;
    UpnpError last;
    r.count = remove_all(why, last, 0);
    if (last != UpnpError::Ok) set_fail(r, last, why + " (" + std::to_string(g.maps.size()) + " left)");
}

void do_external_ip(UpnpResult& r)
{
    Globals& g = G();
    bool fresh = g.router.type == UpnpRouterType::None;
    if (!ensure_router(r)) return;
    if (fresh) return;  // the search just asked
    Router& rt = g.router;
    std::string ip, why;
    if (rt.type == UpnpRouterType::Igd)
    {
        int rc = 0;
        ip = igd_external_ip(rt, rc);
        if (rc != UPNPCOMMAND_SUCCESS) why = igd_words(rc);
        if (rc != UPNPCOMMAND_SUCCESS)
        {
            set_fail(r, igd_error(rc), why);
            return;
        }
    }
    else if (rt.type == UpnpRouterType::NatPmp || rt.natpmp)
    {
        natpmpresp_t resp{};
        int rr = natpmp_exchange(rt.address, [](natpmp_t* n) { return sendpublicaddressrequest(n); }, resp, ROUTER_OP_MS);
        if (rr < 0)
        {
            set_fail(r, natpmp_error(rr), "NAT-PMP: " + natpmp_words(rr));
            return;
        }
        char buf[INET_ADDRSTRLEN] = {0};
        inet_ntop(AF_INET, &resp.pnu.publicaddress.addr, buf, sizeof buf);
        ip = buf;
    }
    else
    {
        ip = pcp_probe_external_ip(rt, why);
        if (ip.empty())
        {
            set_fail(r, UpnpError::Failed, "PCP: " + why);
            return;
        }
    }
    rt.external_ip = ip;
    publish();
    fill_router(r, rt);
}

// ---------------------------------------------------------------------------------------------------------------------
// Renewals
// ---------------------------------------------------------------------------------------------------------------------

void do_renewals()
{
    Globals& g = G();
    auto now = Clock::now();
    bool auto_renew = options_copy().auto_renew;
    std::vector<UpnpResult> events;
    for (std::size_t i = 0; i < g.maps.size();)
    {
        Mapping& m = g.maps[i];
        if (m.renew_at > now)
        {
            ++i;
            continue;
        }
        auto t0 = Clock::now();
        Mapping attempt = m;
        std::string why;
        UpnpError e = request_mapping(attempt, why, ROUTER_OP_MS);
        UpnpResult r = blank_result(UpnpResultKind::Renewed, 0);
        if (e == UpnpError::Ok && attempt.external_port == m.external_port)
        {
            m = attempt;
            m.fails = 0;
            schedule(m, auto_renew);
            fill_mapping(r, m);
            fill_router(r, g.router);
            r.success = true;
            r.elapsed_ms = ms_since(t0);
            events.push_back(r);
            ++i;
            continue;
        }
        if (e == UpnpError::Ok) why = "the router moved it to port " + std::to_string(attempt.external_port);
        m.fails++;
        fill_mapping(r, m);
        fill_router(r, g.router);
        r.elapsed_ms = ms_since(t0);
        if (Clock::now() >= m.expires_at)
        {
            r.kind = static_cast<std::int32_t>(UpnpResultKind::Lost);
            set_fail(r, e == UpnpError::Ok ? UpnpError::Failed : e, "the mapping ran out: " + why);
            events.push_back(r);
            g.maps.erase(g.maps.begin() + static_cast<std::ptrdiff_t>(i));
            continue;
        }
        r.kind = static_cast<std::int32_t>(UpnpResultKind::RenewFailed);
        set_fail(r, e == UpnpError::Ok ? UpnpError::Failed : e, why);
        events.push_back(r);
        auto retry = Clock::now() + std::chrono::seconds(RETRY_RENEW_S);
        m.renew_at = std::min(retry, m.expires_at);
        ++i;
    }
    publish();
    for (auto& r : events) emit_listener(r);
}

Clock::time_point next_renewal()
{
    Clock::time_point t = Clock::time_point::max();
    for (const auto& m : G().maps) t = std::min(t, m.renew_at);
    return t;
}

// ---------------------------------------------------------------------------------------------------------------------
// The worker
// ---------------------------------------------------------------------------------------------------------------------

void run_job(Job& job)
{
    auto t0 = Clock::now();
    UpnpResult r = blank_result(job.kind, job.id);
    job.run(r);
    r.success = r.error == 0;
    r.elapsed_ms = ms_since(t0);
    if (job.cb) job.cb.call(r);
}

void worker_main()
{
    Globals& g = G();
    upnp_net::init_sockets();
    for (;;)
    {
        Job job;
        {
            std::unique_lock<std::mutex> lk(g.mx);
            auto until = next_renewal();
            auto ready = [&] { return g.stop || !g.jobs.empty(); };
            if (until == Clock::time_point::max()) g.cv.wait(lk, ready);
            else g.cv.wait_until(lk, until, ready);
            if (g.stop) break;
            if (!g.jobs.empty())
            {
                job = std::move(g.jobs.front());
                g.jobs.pop_front();
                g.running_job = true;
            }
        }
        if (job.run)
        {
            run_job(job);
            job = Job{};  // the callback handle goes now, not at the next wait
            std::lock_guard<std::mutex> lk(g.mx);
            g.running_job = false;
        }
        if (next_renewal() <= Clock::now()) do_renewals();
    }
    // Stopping: the requests that wait are cancelled, then our mappings are removed
    std::deque<Job> cancelled;
    {
        std::lock_guard<std::mutex> lk(g.mx);
        cancelled.swap(g.jobs);
    }
    for (auto& j : cancelled)
    {
        UpnpResult r = blank_result(j.kind, j.id);
        set_fail(r, UpnpError::Cancelled, "upnp_shutdown came first");
        if (j.cb) j.cb.call(r);
    }
    cancelled.clear();
    std::string why;
    UpnpError last;
    remove_all(why, last, SHUTDOWN_BUDGET_MS);
}

void start_worker_locked()
{
    Globals& g = G();
    if (g.worker.joinable()) return;
    g.stop = false;
    g.worker = std::thread(worker_main);
}

// Queues a job; on a refusal its callback still gets one result
int submit(UpnpResultKind kind, const GMFunction& cb, std::function<void(UpnpResult&)> run, const char* fname)
{
    Globals& g = G();
    if (!cb) return fail(UpnpError::InvalidArgument, std::string(fname) + ": on_done must be a function");
    int id;
    {
        std::lock_guard<std::mutex> lk(g.mx);
        if (g.jobs.size() + (g.running_job ? 1 : 0) >= MAX_PENDING)
        {
            g.last_error = std::string(fname) + ": too many requests waiting (64)";
            UpnpResult r = blank_result(kind, 0);
            set_fail(r, UpnpError::Busy, g.last_error);
            cb.call(r);
            return code(UpnpError::Busy);
        }
        g.next_id = g.next_id >= 0x7ffffff0 ? 1 : g.next_id + 1;
        id = g.next_id;
        Job j;
        j.id = id;
        j.kind = kind;
        j.cb = cb;
        j.run = std::move(run);
        g.jobs.push_back(std::move(j));
        start_worker_locked();
        g.last_error.clear();
    }
    g.cv.notify_all();
    return id;
}

// A request refused before it was queued: its callback gets the failure too
int reject(UpnpResultKind kind, const GMFunction& cb, UpnpError e, const std::string& m)
{
    set_error(m);
    if (cb)
    {
        UpnpResult r = blank_result(kind, 0);
        set_fail(r, e, m);
        cb.call(r);
    }
    return code(e);
}

bool valid_protocol(int p) { return p == static_cast<int>(UpnpProtocol::Tcp) || p == static_cast<int>(UpnpProtocol::Udp); }
bool valid_port(int p) { return p >= 1 && p <= 65535; }
}  // namespace

// =====================================================================================================================
// The functions GameMaker calls
// =====================================================================================================================

std::string upnp_get_version()
{
    return std::string("GMUPnP ") + GMUPNP_VERSION + " (miniupnpc 2.3.5, libnatpmp 20230423)";
}

std::string upnp_last_error()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().last_error;
}

bool upnp_is_supported()
{
    return true;
}

std::int32_t upnp_set_options(const std::optional<UpnpOptions>& options)
{
    Options o;
    if (options)
    {
        const UpnpOptions& s = *options;
        if (s.timeout_ms)
        {
            if (*s.timeout_ms < 100 || *s.timeout_ms > 10000) return fail(UpnpError::InvalidArgument, "upnp_set_options: timeout_ms must be 100..10000");
            o.timeout_ms = *s.timeout_ms;
        }
        if (s.router_types)
        {
            if (*s.router_types < 1 || *s.router_types > 7)
                return fail(UpnpError::InvalidArgument, "upnp_set_options: router_types must be UpnpRouterTypeMask bits (1..7)");
            o.types = *s.router_types;
        }
        if (s.gateway && !s.gateway->empty())
        {
            if (!upnp_net::is_ipv4(*s.gateway)) return fail(UpnpError::InvalidArgument, "upnp_set_options: gateway must be an IPv4 address ('" + *s.gateway + "')");
            o.gateway = *s.gateway;
        }
        if (s.igd_url && !s.igd_url->empty())
        {
            if (s.igd_url->rfind("http://", 0) != 0) return fail(UpnpError::InvalidArgument, "upnp_set_options: igd_url must start with http://");
            o.igd_url = *s.igd_url;
        }
        if (s.multicast_if) o.multicast_if = *s.multicast_if;
        if (s.internal_client && !s.internal_client->empty())
        {
            if (!upnp_net::is_ipv4(*s.internal_client))
                return fail(UpnpError::InvalidArgument, "upnp_set_options: internal_client must be an IPv4 address ('" + *s.internal_client + "')");
            o.internal_client = *s.internal_client;
        }
        if (s.auto_renew) o.auto_renew = *s.auto_renew;
    }
    Globals& g = G();
    {
        std::lock_guard<std::mutex> lk(g.mx);
        g.opts = o;
        g.reset_router = true;
        g.state = static_cast<int>(UpnpState::Idle);
        g.router_type = 0;
        g.external_ip.clear();
        g.local_address.clear();
        g.router_address.clear();
        g.last_error.clear();
    }
    return 0;
}

std::int32_t upnp_set_listener(const GMFunction& on_event)
{
    if (!on_event) return fail(UpnpError::InvalidArgument, "upnp_set_listener: on_event must be a function");
    std::lock_guard<std::mutex> lk(G().mx);
    G().listener = on_event;
    G().last_error.clear();
    return 0;
}

std::int32_t upnp_clear_listener()
{
    std::lock_guard<std::mutex> lk(G().mx);
    G().listener = nullptr;
    G().last_error.clear();
    return 0;
}

std::int32_t upnp_shutdown()
{
    Globals& g = G();
    std::thread w;
    {
        std::lock_guard<std::mutex> lk(g.mx);
        g.stop = true;
        w = std::move(g.worker);
    }
    g.cv.notify_all();
    if (w.joinable()) w.join();
    std::lock_guard<std::mutex> lk(g.mx);
    g.stop = false;
    g.listener = nullptr;
    g.reset_router = true;
    g.state = static_cast<int>(UpnpState::Idle);
    g.router_type = 0;
    g.external_ip.clear();
    g.local_address.clear();
    g.router_address.clear();
    g.mapping_count = static_cast<int>(g.maps.size());  // what the router did not let go of
    g.last_error.clear();
    return 0;
}

std::int32_t upnp_discover(const GMFunction& on_done)
{
    return submit(UpnpResultKind::Discover, on_done, [](UpnpResult& r) {
        {
            std::lock_guard<std::mutex> lk(G().mx);
            G().reset_router = false;
        }
        do_discover(r);
    }, "upnp_discover");
}

std::int32_t upnp_get_external_ip(const GMFunction& on_done)
{
    return submit(UpnpResultKind::ExternalIp, on_done, [](UpnpResult& r) { do_external_ip(r); }, "upnp_get_external_ip");
}

std::int32_t upnp_add_port(std::int32_t protocol, std::int32_t internal_port, std::int32_t external_port, std::int32_t lifetime,
                           std::string_view description, const GMFunction& on_done)
{
    const auto k = UpnpResultKind::AddPort;
    if (!on_done) return fail(UpnpError::InvalidArgument, "upnp_add_port: on_done must be a function");
    if (!valid_protocol(protocol)) return reject(k, on_done, UpnpError::InvalidArgument, "upnp_add_port: protocol must be UpnpProtocol.Tcp or Udp");
    if (!valid_port(internal_port)) return reject(k, on_done, UpnpError::InvalidArgument, "upnp_add_port: internal_port must be 1..65535");
    if (external_port != 0 && !valid_port(external_port))
        return reject(k, on_done, UpnpError::InvalidArgument, "upnp_add_port: external_port must be 0 (same as internal) or 1..65535");
    if (lifetime < 0 || lifetime > MAX_LIFETIME) return reject(k, on_done, UpnpError::InvalidArgument, "upnp_add_port: lifetime must be 0..604800 seconds");
    int life = lifetime == 0 ? DEFAULT_LIFETIME : lifetime;
    std::string desc = clean_description(description);
    return submit(k, on_done, [=](UpnpResult& r) { do_add_port(r, protocol, internal_port, external_port, life, desc); }, "upnp_add_port");
}

std::int32_t upnp_remove_port(std::int32_t protocol, std::int32_t external_port, const GMFunction& on_done)
{
    const auto k = UpnpResultKind::RemovePort;
    if (!on_done) return fail(UpnpError::InvalidArgument, "upnp_remove_port: on_done must be a function");
    if (!valid_protocol(protocol)) return reject(k, on_done, UpnpError::InvalidArgument, "upnp_remove_port: protocol must be UpnpProtocol.Tcp or Udp");
    if (!valid_port(external_port)) return reject(k, on_done, UpnpError::InvalidArgument, "upnp_remove_port: external_port must be 1..65535");
    return submit(k, on_done, [=](UpnpResult& r) { do_remove_port(r, protocol, external_port); }, "upnp_remove_port");
}

std::int32_t upnp_list_ports(const GMFunction& on_done)
{
    return submit(UpnpResultKind::ListPorts, on_done, [](UpnpResult& r) { do_list_ports(r); }, "upnp_list_ports");
}

std::int32_t upnp_remove_all(const GMFunction& on_done)
{
    return submit(UpnpResultKind::RemoveAll, on_done, [](UpnpResult& r) { do_remove_all(r); }, "upnp_remove_all");
}

std::int32_t upnp_get_state()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().state;
}

std::int32_t upnp_get_router_type()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().router_type;
}

std::string upnp_get_external_ip_cached()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().external_ip;
}

std::string upnp_get_local_address()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().local_address;
}

std::string upnp_get_router_address()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().router_address;
}

std::int32_t upnp_get_mapping_count()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return G().mapping_count;
}

std::int32_t upnp_get_pending_count()
{
    std::lock_guard<std::mutex> lk(G().mx);
    return static_cast<std::int32_t>(G().jobs.size() + (G().running_job ? 1 : 0));
}

#ifdef GMUPNP_CORE_TEST
// tests/core/core_test.cpp: runs the router work on the calling thread, without the worker and without GameMaker
namespace upnp_core_test
{
UpnpResult finish(UpnpResult r)
{
    r.success = r.error == 0;
    return r;
}
UpnpResult discover()
{
    UpnpResult r = blank_result(UpnpResultKind::Discover, 0);
    {
        std::lock_guard<std::mutex> lk(G().mx);
        G().reset_router = false;
    }
    do_discover(r);
    return finish(r);
}
UpnpResult external_ip()
{
    UpnpResult r = blank_result(UpnpResultKind::ExternalIp, 0);
    do_external_ip(r);
    return finish(r);
}
UpnpResult add_port(int protocol, int internal_port, int external_port, int lifetime, const std::string& description)
{
    UpnpResult r = blank_result(UpnpResultKind::AddPort, 0);
    do_add_port(r, protocol, internal_port, external_port, lifetime == 0 ? DEFAULT_LIFETIME : lifetime, clean_description(description));
    return finish(r);
}
UpnpResult remove_port(int protocol, int external_port)
{
    UpnpResult r = blank_result(UpnpResultKind::RemovePort, 0);
    do_remove_port(r, protocol, external_port);
    return finish(r);
}
UpnpResult list_ports()
{
    UpnpResult r = blank_result(UpnpResultKind::ListPorts, 0);
    do_list_ports(r);
    return finish(r);
}
UpnpResult remove_all()
{
    UpnpResult r = blank_result(UpnpResultKind::RemoveAll, 0);
    do_remove_all(r);
    return finish(r);
}
void renew_due() { do_renewals(); }
void force_renew_now()
{
    for (auto& m : G().maps) m.renew_at = Clock::now();
}
void on_event(std::function<void(const UpnpResult&)> f) { g_test_listener = std::move(f); }
int mapping_count() { return static_cast<int>(G().maps.size()); }
std::string description_of(const std::string& in) { return clean_description(in); }
}  // namespace upnp_core_test
#endif
