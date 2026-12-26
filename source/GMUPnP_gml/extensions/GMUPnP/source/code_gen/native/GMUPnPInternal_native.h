// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
    enum class UpnpError : std::int32_t
    {
        Ok = 0,
        InvalidArgument = -1,
        NotSupported = -2,
        Busy = -3,
        NoRouter = -4,
        Refused = -5,
        Conflict = -6,
        NotFound = -7,
        Timeout = -8,
        Failed = -9,
        Cancelled = -10
    };

    enum class UpnpRouterType : std::int32_t
    {
        None = 0,
        Igd = 1,
        Pcp = 2,
        NatPmp = 3
    };

    enum class UpnpProtocol : std::int32_t
    {
        Tcp = 1,
        Udp = 2
    };

    enum class UpnpRouterTypeMask : std::int32_t
    {
        Igd = 1,
        Pcp = 2,
        NatPmp = 4,
        All = 7
    };

    enum class UpnpState : std::int32_t
    {
        Idle = 0,
        Discovering = 1,
        Ready = 2,
        NoRouter = 3
    };

    enum class UpnpResultKind : std::int32_t
    {
        Discover = 1,
        ExternalIp = 2,
        AddPort = 3,
        RemovePort = 4,
        ListPorts = 5,
        RemoveAll = 6,
        Renewed = 7,
        RenewFailed = 8,
        Lost = 9
    };

}


namespace gm_structs
{
    struct UpnpOptions;
    struct UpnpMapping;
    struct UpnpResult;

    struct UpnpOptions
    {
        std::optional<std::int32_t> timeout_ms;
        std::optional<std::int32_t> router_types;
        std::optional<std::string> gateway;
        std::optional<std::string> igd_url;
        std::optional<std::string> multicast_if;
        std::optional<std::string> internal_client;
        std::optional<bool> auto_renew;
    };

    struct UpnpMapping
    {
        std::int32_t protocol;
        std::int32_t external_port;
        std::int32_t internal_port;
        std::string internal_client;
        std::string description;
        std::int32_t lifetime;
        bool enabled;
        bool mine;
    };

    struct UpnpResult
    {
        std::int32_t kind;
        std::int32_t request;
        bool success;
        std::int32_t error;
        std::string message;
        std::int32_t router_type;
        std::string router_name;
        std::string router_address;
        std::string local_address;
        std::string external_ip;
        bool double_nat;
        std::int32_t protocol;
        std::int32_t external_port;
        std::int32_t internal_port;
        std::string internal_client;
        std::string description;
        std::int32_t lifetime;
        std::int32_t count;
        std::vector<gm_structs::UpnpMapping> mappings;
        std::int32_t elapsed_ms;
    };

}

namespace gm::wire::codec
{
    template<>
    inline void writeValue<gm_structs::UpnpOptions>(gm::byteio::IByteWriter& _buf, const gm_structs::UpnpOptions& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.timeout_ms);
        gm::wire::codec::writeValue(_buf, obj.router_types);
        gm::wire::codec::writeValue(_buf, obj.gateway);
        gm::wire::codec::writeValue(_buf, obj.igd_url);
        gm::wire::codec::writeValue(_buf, obj.multicast_if);
        gm::wire::codec::writeValue(_buf, obj.internal_client);
        gm::wire::codec::writeValue(_buf, obj.auto_renew);
    }

    template<>
    inline gm_structs::UpnpOptions readValue<gm_structs::UpnpOptions>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::UpnpOptions obj;
        obj.timeout_ms = gm::wire::codec::readOptional<std::int32_t>(_buf);
        obj.router_types = gm::wire::codec::readOptional<std::int32_t>(_buf);
        obj.gateway = gm::wire::codec::readOptional<std::string>(_buf);
        obj.igd_url = gm::wire::codec::readOptional<std::string>(_buf);
        obj.multicast_if = gm::wire::codec::readOptional<std::string>(_buf);
        obj.internal_client = gm::wire::codec::readOptional<std::string>(_buf);
        obj.auto_renew = gm::wire::codec::readOptional<bool>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::UpnpMapping>(gm::byteio::IByteWriter& _buf, const gm_structs::UpnpMapping& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.protocol);
        gm::wire::codec::writeValue(_buf, obj.external_port);
        gm::wire::codec::writeValue(_buf, obj.internal_port);
        gm::wire::codec::writeValue(_buf, obj.internal_client);
        gm::wire::codec::writeValue(_buf, obj.description);
        gm::wire::codec::writeValue(_buf, obj.lifetime);
        gm::wire::codec::writeValue(_buf, obj.enabled);
        gm::wire::codec::writeValue(_buf, obj.mine);
    }

    template<>
    inline gm_structs::UpnpMapping readValue<gm_structs::UpnpMapping>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::UpnpMapping obj;
        obj.protocol = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.external_port = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.internal_port = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.internal_client = gm::wire::codec::readValue<std::string>(_buf);
        obj.description = gm::wire::codec::readValue<std::string>(_buf);
        obj.lifetime = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.enabled = gm::wire::codec::readValue<bool>(_buf);
        obj.mine = gm::wire::codec::readValue<bool>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::UpnpResult>(gm::byteio::IByteWriter& _buf, const gm_structs::UpnpResult& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.kind);
        gm::wire::codec::writeValue(_buf, obj.request);
        gm::wire::codec::writeValue(_buf, obj.success);
        gm::wire::codec::writeValue(_buf, obj.error);
        gm::wire::codec::writeValue(_buf, obj.message);
        gm::wire::codec::writeValue(_buf, obj.router_type);
        gm::wire::codec::writeValue(_buf, obj.router_name);
        gm::wire::codec::writeValue(_buf, obj.router_address);
        gm::wire::codec::writeValue(_buf, obj.local_address);
        gm::wire::codec::writeValue(_buf, obj.external_ip);
        gm::wire::codec::writeValue(_buf, obj.double_nat);
        gm::wire::codec::writeValue(_buf, obj.protocol);
        gm::wire::codec::writeValue(_buf, obj.external_port);
        gm::wire::codec::writeValue(_buf, obj.internal_port);
        gm::wire::codec::writeValue(_buf, obj.internal_client);
        gm::wire::codec::writeValue(_buf, obj.description);
        gm::wire::codec::writeValue(_buf, obj.lifetime);
        gm::wire::codec::writeValue(_buf, obj.count);
        gm::wire::codec::writeValue(_buf, obj.mappings);
        gm::wire::codec::writeValue(_buf, obj.elapsed_ms);
    }

    template<>
    inline gm_structs::UpnpResult readValue<gm_structs::UpnpResult>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::UpnpResult obj;
        obj.kind = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.request = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.success = gm::wire::codec::readValue<bool>(_buf);
        obj.error = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.message = gm::wire::codec::readValue<std::string>(_buf);
        obj.router_type = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.router_name = gm::wire::codec::readValue<std::string>(_buf);
        obj.router_address = gm::wire::codec::readValue<std::string>(_buf);
        obj.local_address = gm::wire::codec::readValue<std::string>(_buf);
        obj.external_ip = gm::wire::codec::readValue<std::string>(_buf);
        obj.double_nat = gm::wire::codec::readValue<bool>(_buf);
        obj.protocol = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.external_port = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.internal_port = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.internal_client = gm::wire::codec::readValue<std::string>(_buf);
        obj.description = gm::wire::codec::readValue<std::string>(_buf);
        obj.lifetime = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.count = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.mappings = gm::wire::codec::readVector<gm_structs::UpnpMapping>(_buf);
        obj.elapsed_ms = gm::wire::codec::readValue<std::int32_t>(_buf);
        return obj;
    }

}

namespace gm::wire::details
{
    template<>
    struct gm_struct_traits<gm_structs::UpnpOptions>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 0;
    };

    template<>
    struct gm_struct_traits<gm_structs::UpnpMapping>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 1;
    };

    template<>
    struct gm_struct_traits<gm_structs::UpnpResult>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 2;
    };

}

std::string upnp_get_version();
std::string upnp_last_error();
bool upnp_is_supported();
std::int32_t upnp_set_options(const std::optional<gm_structs::UpnpOptions>& options);
std::int32_t upnp_set_listener(const gm::wire::GMFunction& on_event);
std::int32_t upnp_clear_listener();
std::int32_t upnp_shutdown();
std::int32_t upnp_discover(const gm::wire::GMFunction& on_done);
std::int32_t upnp_get_external_ip(const gm::wire::GMFunction& on_done);
std::int32_t upnp_add_port(std::int32_t protocol, std::int32_t internal_port, std::int32_t external_port, std::int32_t lifetime, std::string_view description, const gm::wire::GMFunction& on_done);
std::int32_t upnp_remove_port(std::int32_t protocol, std::int32_t external_port, const gm::wire::GMFunction& on_done);
std::int32_t upnp_list_ports(const gm::wire::GMFunction& on_done);
std::int32_t upnp_remove_all(const gm::wire::GMFunction& on_done);
std::int32_t upnp_get_state();
std::int32_t upnp_get_router_type();
std::string upnp_get_external_ip_cached();
std::string upnp_get_local_address();
std::string upnp_get_router_address();
std::int32_t upnp_get_mapping_count();
std::int32_t upnp_get_pending_count();
