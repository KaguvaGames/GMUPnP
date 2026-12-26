// ##### extgen :: Auto-generated file do not edit!! #####

#include "GMUPnPInternal_native.h"
#include "GMUPnPInternal_exports.h"

using namespace gm_structs;
using namespace gm::wire::codec;

static gm::runtime::DispatchQueue __dispatch_queue;

// Internal function used for fetching dispatched function calls to GML
GMEXPORT double __EXT_NATIVE__GMUPnP_invocation_handler(char* __ret_buffer, double __ret_buffer_length)
{
    gm::byteio::BufferWriter __bw{ __ret_buffer, static_cast<size_t>(__ret_buffer_length) };
    return __dispatch_queue.fetch(__bw);
}

GMEXPORT char* __EXT_NATIVE__upnp_get_version()
{
    static std::string __result;
    __result = upnp_get_version();
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE__upnp_last_error()
{
    static std::string __result;
    __result = upnp_last_error();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE__upnp_is_supported()
{
    auto&& __result = upnp_is_supported();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_set_options(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: options, type: optional<struct UpnpOptions>
    std::optional<gm_structs::UpnpOptions> options = gm::wire::codec::readOptional<gm_structs::UpnpOptions>(__br);

    auto&& __result = upnp_set_options(options);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_set_listener(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: on_event, type: Function
    gm::wire::GMFunction on_event = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_set_listener(on_event);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_clear_listener()
{
    auto&& __result = upnp_clear_listener();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_shutdown()
{
    auto&& __result = upnp_shutdown();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_discover(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: on_done, type: Function
    gm::wire::GMFunction on_done = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_discover(on_done);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_get_external_ip(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: on_done, type: Function
    gm::wire::GMFunction on_done = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_get_external_ip(on_done);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_add_port(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: protocol, type: Int32
    std::int32_t protocol = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: internal_port, type: Int32
    std::int32_t internal_port = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: external_port, type: Int32
    std::int32_t external_port = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: lifetime, type: Int32
    std::int32_t lifetime = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: description, type: String
    std::string_view description = gm::wire::codec::readValue<std::string_view>(__br);

    // field: on_done, type: Function
    gm::wire::GMFunction on_done = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_add_port(protocol, internal_port, external_port, lifetime, description, on_done);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_remove_port(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: protocol, type: Int32
    std::int32_t protocol = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: external_port, type: Int32
    std::int32_t external_port = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: on_done, type: Function
    gm::wire::GMFunction on_done = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_remove_port(protocol, external_port, on_done);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_list_ports(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: on_done, type: Function
    gm::wire::GMFunction on_done = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_list_ports(on_done);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_remove_all(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: on_done, type: Function
    gm::wire::GMFunction on_done = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = upnp_remove_all(on_done);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_get_state()
{
    auto&& __result = upnp_get_state();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_get_router_type()
{
    auto&& __result = upnp_get_router_type();
    return static_cast<double>(__result);
}

GMEXPORT char* __EXT_NATIVE__upnp_get_external_ip_cached()
{
    static std::string __result;
    __result = upnp_get_external_ip_cached();
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE__upnp_get_local_address()
{
    static std::string __result;
    __result = upnp_get_local_address();
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE__upnp_get_router_address()
{
    static std::string __result;
    __result = upnp_get_router_address();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE__upnp_get_mapping_count()
{
    auto&& __result = upnp_get_mapping_count();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__upnp_get_pending_count()
{
    auto&& __result = upnp_get_pending_count();
    return static_cast<double>(__result);
}

