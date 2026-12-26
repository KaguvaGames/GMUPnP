// ##### extgen :: Auto-generated file do not edit!! #####

// #####################################################################
// # Macros
// #####################################################################

// #####################################################################
// # Enums
// #####################################################################

enum UpnpError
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
}

enum UpnpRouterType
{
    None = 0,
    Igd = 1,
    Pcp = 2,
    NatPmp = 3
}

enum UpnpProtocol
{
    Tcp = 1,
    Udp = 2
}

enum UpnpRouterTypeMask
{
    Igd = 1,
    Pcp = 2,
    NatPmp = 4,
    All = 7
}

enum UpnpState
{
    Idle = 0,
    Discovering = 1,
    Ready = 2,
    NoRouter = 3
}

enum UpnpResultKind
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
}

// #####################################################################
// # Constructors
// #####################################################################

/**
 * @returns {Struct.UpnpOptions}
 */
function UpnpOptions() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 3853433920;

    self.timeout_ms = undefined;
    self.router_types = undefined;
    self.gateway = undefined;
    self.igd_url = undefined;
    self.multicast_if = undefined;
    self.internal_client = undefined;
    self.auto_renew = undefined;

}

/**
 * @returns {Struct.UpnpMapping}
 */
function UpnpMapping() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 1435393952;

    self.protocol = undefined;
    self.external_port = undefined;
    self.internal_port = undefined;
    self.internal_client = undefined;
    self.description = undefined;
    self.lifetime = undefined;
    self.enabled = undefined;
    self.mine = undefined;

}

/**
 * @returns {Struct.UpnpResult}
 */
function UpnpResult() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 335614247;

    self.kind = undefined;
    self.request = undefined;
    self.success = undefined;
    self.error = undefined;
    self.message = undefined;
    self.router_type = undefined;
    self.router_name = undefined;
    self.router_address = undefined;
    self.local_address = undefined;
    self.external_ip = undefined;
    self.double_nat = undefined;
    self.protocol = undefined;
    self.external_port = undefined;
    self.internal_port = undefined;
    self.internal_client = undefined;
    self.description = undefined;
    self.lifetime = undefined;
    self.count = undefined;
    self.mappings = undefined;
    self.elapsed_ms = undefined;

}

// #####################################################################
// # Codecs
// #####################################################################

/**
 * @func __UpnpOptions_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.UpnpOptions} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __UpnpOptions_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: timeout_ms, type: optional<Int32>
        if (is_undefined(self.timeout_ms))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_numeric(self.timeout_ms)) show_error($"{_where} :: self.timeout_ms expected number", true);
            buffer_write(_buffer, buffer_s32, self.timeout_ms);
        }

        // field: router_types, type: optional<Int32>
        if (is_undefined(self.router_types))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_numeric(self.router_types)) show_error($"{_where} :: self.router_types expected number", true);
            buffer_write(_buffer, buffer_s32, self.router_types);
        }

        // field: gateway, type: optional<String>
        if (is_undefined(self.gateway))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_string(self.gateway)) show_error($"{_where} :: self.gateway expected string", true);
            buffer_write(_buffer, buffer_u32, string_byte_length(self.gateway));
            buffer_write(_buffer, buffer_string, self.gateway);
        }

        // field: igd_url, type: optional<String>
        if (is_undefined(self.igd_url))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_string(self.igd_url)) show_error($"{_where} :: self.igd_url expected string", true);
            buffer_write(_buffer, buffer_u32, string_byte_length(self.igd_url));
            buffer_write(_buffer, buffer_string, self.igd_url);
        }

        // field: multicast_if, type: optional<String>
        if (is_undefined(self.multicast_if))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_string(self.multicast_if)) show_error($"{_where} :: self.multicast_if expected string", true);
            buffer_write(_buffer, buffer_u32, string_byte_length(self.multicast_if));
            buffer_write(_buffer, buffer_string, self.multicast_if);
        }

        // field: internal_client, type: optional<String>
        if (is_undefined(self.internal_client))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_string(self.internal_client)) show_error($"{_where} :: self.internal_client expected string", true);
            buffer_write(_buffer, buffer_u32, string_byte_length(self.internal_client));
            buffer_write(_buffer, buffer_string, self.internal_client);
        }

        // field: auto_renew, type: optional<Bool>
        if (is_undefined(self.auto_renew))
        {
            buffer_write(_buffer, buffer_bool, false);
        }
        else
        {
            buffer_write(_buffer, buffer_bool, true);
            if (!is_bool(self.auto_renew)) show_error($"{_where} :: self.auto_renew expected bool", true);
            buffer_write(_buffer, buffer_bool, self.auto_renew);
        }

    }
}

/**
 * @func __UpnpOptions_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.UpnpOptions}
 * @ignore
 */
function __UpnpOptions_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new UpnpOptions();
    with (_inst)
    {
        // field: timeout_ms, type: optional<Int32>
        if (buffer_read(_buffer, buffer_bool))
        {
            self.timeout_ms = buffer_read(_buffer, buffer_s32);
        }
        else
        {
            self.timeout_ms = undefined;
        }

        // field: router_types, type: optional<Int32>
        if (buffer_read(_buffer, buffer_bool))
        {
            self.router_types = buffer_read(_buffer, buffer_s32);
        }
        else
        {
            self.router_types = undefined;
        }

        // field: gateway, type: optional<String>
        if (buffer_read(_buffer, buffer_bool))
        {
            buffer_read(_buffer, buffer_u32);
            self.gateway = buffer_read(_buffer, buffer_string);
        }
        else
        {
            self.gateway = undefined;
        }

        // field: igd_url, type: optional<String>
        if (buffer_read(_buffer, buffer_bool))
        {
            buffer_read(_buffer, buffer_u32);
            self.igd_url = buffer_read(_buffer, buffer_string);
        }
        else
        {
            self.igd_url = undefined;
        }

        // field: multicast_if, type: optional<String>
        if (buffer_read(_buffer, buffer_bool))
        {
            buffer_read(_buffer, buffer_u32);
            self.multicast_if = buffer_read(_buffer, buffer_string);
        }
        else
        {
            self.multicast_if = undefined;
        }

        // field: internal_client, type: optional<String>
        if (buffer_read(_buffer, buffer_bool))
        {
            buffer_read(_buffer, buffer_u32);
            self.internal_client = buffer_read(_buffer, buffer_string);
        }
        else
        {
            self.internal_client = undefined;
        }

        // field: auto_renew, type: optional<Bool>
        if (buffer_read(_buffer, buffer_bool))
        {
            self.auto_renew = bool(buffer_read(_buffer, buffer_bool));
        }
        else
        {
            self.auto_renew = undefined;
        }

    }

    return _inst;
}

/**
 * @func __UpnpMapping_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.UpnpMapping} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __UpnpMapping_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: protocol, type: Int32
        if (!is_numeric(self.protocol)) show_error($"{_where} :: self.protocol expected number", true);
        buffer_write(_buffer, buffer_s32, self.protocol);

        // field: external_port, type: Int32
        if (!is_numeric(self.external_port)) show_error($"{_where} :: self.external_port expected number", true);
        buffer_write(_buffer, buffer_s32, self.external_port);

        // field: internal_port, type: Int32
        if (!is_numeric(self.internal_port)) show_error($"{_where} :: self.internal_port expected number", true);
        buffer_write(_buffer, buffer_s32, self.internal_port);

        // field: internal_client, type: String
        if (!is_string(self.internal_client)) show_error($"{_where} :: self.internal_client expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.internal_client));
        buffer_write(_buffer, buffer_string, self.internal_client);

        // field: description, type: String
        if (!is_string(self.description)) show_error($"{_where} :: self.description expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.description));
        buffer_write(_buffer, buffer_string, self.description);

        // field: lifetime, type: Int32
        if (!is_numeric(self.lifetime)) show_error($"{_where} :: self.lifetime expected number", true);
        buffer_write(_buffer, buffer_s32, self.lifetime);

        // field: enabled, type: Bool
        if (!is_bool(self.enabled)) show_error($"{_where} :: self.enabled expected bool", true);
        buffer_write(_buffer, buffer_bool, self.enabled);

        // field: mine, type: Bool
        if (!is_bool(self.mine)) show_error($"{_where} :: self.mine expected bool", true);
        buffer_write(_buffer, buffer_bool, self.mine);

    }
}

/**
 * @func __UpnpMapping_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.UpnpMapping}
 * @ignore
 */
function __UpnpMapping_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new UpnpMapping();
    with (_inst)
    {
        // field: protocol, type: Int32
        self.protocol = buffer_read(_buffer, buffer_s32);

        // field: external_port, type: Int32
        self.external_port = buffer_read(_buffer, buffer_s32);

        // field: internal_port, type: Int32
        self.internal_port = buffer_read(_buffer, buffer_s32);

        // field: internal_client, type: String
        buffer_read(_buffer, buffer_u32);
        self.internal_client = buffer_read(_buffer, buffer_string);

        // field: description, type: String
        buffer_read(_buffer, buffer_u32);
        self.description = buffer_read(_buffer, buffer_string);

        // field: lifetime, type: Int32
        self.lifetime = buffer_read(_buffer, buffer_s32);

        // field: enabled, type: Bool
        self.enabled = bool(buffer_read(_buffer, buffer_bool));

        // field: mine, type: Bool
        self.mine = bool(buffer_read(_buffer, buffer_bool));

    }

    return _inst;
}

/**
 * @func __UpnpResult_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.UpnpResult} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __UpnpResult_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: kind, type: Int32
        if (!is_numeric(self.kind)) show_error($"{_where} :: self.kind expected number", true);
        buffer_write(_buffer, buffer_s32, self.kind);

        // field: request, type: Int32
        if (!is_numeric(self.request)) show_error($"{_where} :: self.request expected number", true);
        buffer_write(_buffer, buffer_s32, self.request);

        // field: success, type: Bool
        if (!is_bool(self.success)) show_error($"{_where} :: self.success expected bool", true);
        buffer_write(_buffer, buffer_bool, self.success);

        // field: error, type: Int32
        if (!is_numeric(self.error)) show_error($"{_where} :: self.error expected number", true);
        buffer_write(_buffer, buffer_s32, self.error);

        // field: message, type: String
        if (!is_string(self.message)) show_error($"{_where} :: self.message expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.message));
        buffer_write(_buffer, buffer_string, self.message);

        // field: router_type, type: Int32
        if (!is_numeric(self.router_type)) show_error($"{_where} :: self.router_type expected number", true);
        buffer_write(_buffer, buffer_s32, self.router_type);

        // field: router_name, type: String
        if (!is_string(self.router_name)) show_error($"{_where} :: self.router_name expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.router_name));
        buffer_write(_buffer, buffer_string, self.router_name);

        // field: router_address, type: String
        if (!is_string(self.router_address)) show_error($"{_where} :: self.router_address expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.router_address));
        buffer_write(_buffer, buffer_string, self.router_address);

        // field: local_address, type: String
        if (!is_string(self.local_address)) show_error($"{_where} :: self.local_address expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.local_address));
        buffer_write(_buffer, buffer_string, self.local_address);

        // field: external_ip, type: String
        if (!is_string(self.external_ip)) show_error($"{_where} :: self.external_ip expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.external_ip));
        buffer_write(_buffer, buffer_string, self.external_ip);

        // field: double_nat, type: Bool
        if (!is_bool(self.double_nat)) show_error($"{_where} :: self.double_nat expected bool", true);
        buffer_write(_buffer, buffer_bool, self.double_nat);

        // field: protocol, type: Int32
        if (!is_numeric(self.protocol)) show_error($"{_where} :: self.protocol expected number", true);
        buffer_write(_buffer, buffer_s32, self.protocol);

        // field: external_port, type: Int32
        if (!is_numeric(self.external_port)) show_error($"{_where} :: self.external_port expected number", true);
        buffer_write(_buffer, buffer_s32, self.external_port);

        // field: internal_port, type: Int32
        if (!is_numeric(self.internal_port)) show_error($"{_where} :: self.internal_port expected number", true);
        buffer_write(_buffer, buffer_s32, self.internal_port);

        // field: internal_client, type: String
        if (!is_string(self.internal_client)) show_error($"{_where} :: self.internal_client expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.internal_client));
        buffer_write(_buffer, buffer_string, self.internal_client);

        // field: description, type: String
        if (!is_string(self.description)) show_error($"{_where} :: self.description expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.description));
        buffer_write(_buffer, buffer_string, self.description);

        // field: lifetime, type: Int32
        if (!is_numeric(self.lifetime)) show_error($"{_where} :: self.lifetime expected number", true);
        buffer_write(_buffer, buffer_s32, self.lifetime);

        // field: count, type: Int32
        if (!is_numeric(self.count)) show_error($"{_where} :: self.count expected number", true);
        buffer_write(_buffer, buffer_s32, self.count);

        // field: mappings, type: struct UpnpMapping[]
        if (!is_array(self.mappings)) show_error($"{_where} :: self.mappings expected array", true);
        var __length__ = array_length(self.mappings);
        buffer_write(_buffer, buffer_u32, __length__);
        for (var _i = 0; _i < __length__; ++_i)
        {
            if (self.mappings[_i].__uid != 1435393952) show_error($"{_where} :: self.mappings[_i] expected UpnpMapping", true);
            __UpnpMapping_encode(self.mappings[_i], _buffer, buffer_tell(_buffer), _where);
        }

        // field: elapsed_ms, type: Int32
        if (!is_numeric(self.elapsed_ms)) show_error($"{_where} :: self.elapsed_ms expected number", true);
        buffer_write(_buffer, buffer_s32, self.elapsed_ms);

    }
}

/**
 * @func __UpnpResult_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.UpnpResult}
 * @ignore
 */
function __UpnpResult_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new UpnpResult();
    with (_inst)
    {
        // field: kind, type: Int32
        self.kind = buffer_read(_buffer, buffer_s32);

        // field: request, type: Int32
        self.request = buffer_read(_buffer, buffer_s32);

        // field: success, type: Bool
        self.success = bool(buffer_read(_buffer, buffer_bool));

        // field: error, type: Int32
        self.error = buffer_read(_buffer, buffer_s32);

        // field: message, type: String
        buffer_read(_buffer, buffer_u32);
        self.message = buffer_read(_buffer, buffer_string);

        // field: router_type, type: Int32
        self.router_type = buffer_read(_buffer, buffer_s32);

        // field: router_name, type: String
        buffer_read(_buffer, buffer_u32);
        self.router_name = buffer_read(_buffer, buffer_string);

        // field: router_address, type: String
        buffer_read(_buffer, buffer_u32);
        self.router_address = buffer_read(_buffer, buffer_string);

        // field: local_address, type: String
        buffer_read(_buffer, buffer_u32);
        self.local_address = buffer_read(_buffer, buffer_string);

        // field: external_ip, type: String
        buffer_read(_buffer, buffer_u32);
        self.external_ip = buffer_read(_buffer, buffer_string);

        // field: double_nat, type: Bool
        self.double_nat = bool(buffer_read(_buffer, buffer_bool));

        // field: protocol, type: Int32
        self.protocol = buffer_read(_buffer, buffer_s32);

        // field: external_port, type: Int32
        self.external_port = buffer_read(_buffer, buffer_s32);

        // field: internal_port, type: Int32
        self.internal_port = buffer_read(_buffer, buffer_s32);

        // field: internal_client, type: String
        buffer_read(_buffer, buffer_u32);
        self.internal_client = buffer_read(_buffer, buffer_string);

        // field: description, type: String
        buffer_read(_buffer, buffer_u32);
        self.description = buffer_read(_buffer, buffer_string);

        // field: lifetime, type: Int32
        self.lifetime = buffer_read(_buffer, buffer_s32);

        // field: count, type: Int32
        self.count = buffer_read(_buffer, buffer_s32);

        // field: mappings, type: struct UpnpMapping[]
        var __length__ = buffer_read(_buffer, buffer_u32);
        self.mappings = array_create(__length__);
        for (var _i = 0; _i < __length__; ++_i)
        {
            self.mappings[_i] = __UpnpMapping_decode(_buffer, buffer_tell(_buffer));
        }

        // field: elapsed_ms, type: Int32
        self.elapsed_ms = buffer_read(_buffer, buffer_s32);

    }

    return _inst;
}

// #####################################################################
// # Functions
// #####################################################################

// Skipping function upnp_get_version (no wrapper is required)


// Skipping function upnp_last_error (no wrapper is required)


// Skipping function upnp_is_supported (no wrapper is required)


/**
 * @param {Struct.UpnpOptions} _options
 * @returns {Real}
 */
function upnp_set_options(_options)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _options, type: optional<struct UpnpOptions>
    if (is_undefined(_options))
    {
        buffer_write(__args_buffer__, buffer_bool, false);
    }
    else
    {
        buffer_write(__args_buffer__, buffer_bool, true);
        if (_options.__uid != 3853433920) show_error($"{_GMFUNCTION_} :: _options expected UpnpOptions", true);
        __UpnpOptions_encode(_options, __args_buffer__, buffer_tell(__args_buffer__), _GMFUNCTION_);
    }

    var __return_value__ = __upnp_set_options(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {Function} _on_event
 * @returns {Real}
 */
function upnp_set_listener(_on_event)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _on_event, type: Function
    if (!is_callable(_on_event)) show_error($"{_GMFUNCTION_} :: _on_event expected callable type", true);
    var _on_event_handle = __ext_core_function_register(_on_event, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_event_handle);

    var __return_value__ = __upnp_set_listener(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function upnp_clear_listener (no wrapper is required)


// Skipping function upnp_shutdown (no wrapper is required)


/**
 * @param {Function} _on_done
 * @returns {Real}
 */
function upnp_discover(_on_done)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _on_done, type: Function
    if (!is_callable(_on_done)) show_error($"{_GMFUNCTION_} :: _on_done expected callable type", true);
    var _on_done_handle = __ext_core_function_register(_on_done, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_done_handle);

    var __return_value__ = __upnp_discover(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {Function} _on_done
 * @returns {Real}
 */
function upnp_get_external_ip(_on_done)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _on_done, type: Function
    if (!is_callable(_on_done)) show_error($"{_GMFUNCTION_} :: _on_done expected callable type", true);
    var _on_done_handle = __ext_core_function_register(_on_done, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_done_handle);

    var __return_value__ = __upnp_get_external_ip(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {Real} _protocol
 * @param {Real} _internal_port
 * @param {Real} _external_port
 * @param {Real} _lifetime
 * @param {String} _description
 * @param {Function} _on_done
 * @returns {Real}
 */
function upnp_add_port(_protocol, _internal_port, _external_port, _lifetime, _description, _on_done)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _protocol, type: Int32
    if (!is_numeric(_protocol)) show_error($"{_GMFUNCTION_} :: _protocol expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _protocol);

    // param: _internal_port, type: Int32
    if (!is_numeric(_internal_port)) show_error($"{_GMFUNCTION_} :: _internal_port expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _internal_port);

    // param: _external_port, type: Int32
    if (!is_numeric(_external_port)) show_error($"{_GMFUNCTION_} :: _external_port expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _external_port);

    // param: _lifetime, type: Int32
    if (!is_numeric(_lifetime)) show_error($"{_GMFUNCTION_} :: _lifetime expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _lifetime);

    // param: _description, type: String
    if (!is_string(_description)) show_error($"{_GMFUNCTION_} :: _description expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_description));
    buffer_write(__args_buffer__, buffer_string, _description);

    // param: _on_done, type: Function
    if (!is_callable(_on_done)) show_error($"{_GMFUNCTION_} :: _on_done expected callable type", true);
    var _on_done_handle = __ext_core_function_register(_on_done, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_done_handle);

    var __return_value__ = __upnp_add_port(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {Real} _protocol
 * @param {Real} _external_port
 * @param {Function} _on_done
 * @returns {Real}
 */
function upnp_remove_port(_protocol, _external_port, _on_done)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _protocol, type: Int32
    if (!is_numeric(_protocol)) show_error($"{_GMFUNCTION_} :: _protocol expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _protocol);

    // param: _external_port, type: Int32
    if (!is_numeric(_external_port)) show_error($"{_GMFUNCTION_} :: _external_port expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _external_port);

    // param: _on_done, type: Function
    if (!is_callable(_on_done)) show_error($"{_GMFUNCTION_} :: _on_done expected callable type", true);
    var _on_done_handle = __ext_core_function_register(_on_done, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_done_handle);

    var __return_value__ = __upnp_remove_port(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {Function} _on_done
 * @returns {Real}
 */
function upnp_list_ports(_on_done)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _on_done, type: Function
    if (!is_callable(_on_done)) show_error($"{_GMFUNCTION_} :: _on_done expected callable type", true);
    var _on_done_handle = __ext_core_function_register(_on_done, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_done_handle);

    var __return_value__ = __upnp_list_ports(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {Function} _on_done
 * @returns {Real}
 */
function upnp_remove_all(_on_done)
{
    var __available__ = __GMUPnP_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMUPnP_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _on_done, type: Function
    if (!is_callable(_on_done)) show_error($"{_GMFUNCTION_} :: _on_done expected callable type", true);
    var _on_done_handle = __ext_core_function_register(_on_done, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _on_done_handle);

    var __return_value__ = __upnp_remove_all(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function upnp_get_state (no wrapper is required)


// Skipping function upnp_get_router_type (no wrapper is required)


// Skipping function upnp_get_external_ip_cached (no wrapper is required)


// Skipping function upnp_get_local_address (no wrapper is required)


// Skipping function upnp_get_router_address (no wrapper is required)


// Skipping function upnp_get_mapping_count (no wrapper is required)


// Skipping function upnp_get_pending_count (no wrapper is required)


/// @ignore
function __GMUPnP_get_decoders()
{
    static __decoders__ = [
        __UpnpOptions_decode,
        __UpnpMapping_decode,
        __UpnpResult_decode
    ];
    return __decoders__;
}
/// @ignore
function __GMUPnP_get_dispatcher()
{
    static __dispatcher__ = new __GMNativeFunctionDispatcher(function(_buffer, _size) {
        // tools/patch_callbacks_web.py
        var _n = __GMUPnP_invocation_handler(_buffer, _size);
        if (_n > 0 && os_browser != browser_not_a_browser)
        {
            var _b = __ext_core_get_async_buffer(); // writes "undefined" over the first byte
            buffer_set_used_size(_b, _n);
            buffer_poke(_b, 0, buffer_u8, EXT_CORE_GM_TYPE_ARRAY);
        }
        return _n;
    }, __GMUPnP_get_decoders());
    return __dispatcher__;
}
/// @ignore
function __GMUPnP_is_available()
{
    static __available__ = extension_exists("GMUPnP");
    return __available__;
}
// #####################################################################
// # Exports
// #####################################################################

#export UpnpError, UpnpRouterType, UpnpProtocol, UpnpRouterTypeMask, UpnpState, UpnpResultKind, UpnpOptions, UpnpMapping, UpnpResult, upnp_set_options, upnp_set_listener, upnp_discover, upnp_get_external_ip, upnp_add_port, upnp_remove_port, upnp_list_ports, upnp_remove_all
