// Made by tools/web/make_web.py: in a browser every function of GMUPnP answers NotSupported (-2); requests still call
// their callback once, with that error.
var GMUPnP_web = {
    text: "",
    queue: [],
    no: function() { this.text = "GMUPnP does not work in a browser: web pages cannot talk to the router"; return -2; },
    // a request: its callback handle is the last 8 bytes of the argument buffer
    request: function(kind, ab, size) {
        var u8 = new Uint8Array(ab instanceof ArrayBuffer ? ab : ab.buffer);
        if (size >= 8 && size <= u8.length) {
            var h = Array.prototype.slice.call(u8, size - 8, size), w = [];
            this.put(w, h); w.push(1, 254); this.u16(w, 1); w.push(249); this.u32(w, 2);   // execute(UpnpResult)
            this.u32(w, kind); this.u32(w, 0); w.push(0); this.u32(w, -2 >>> 0); this.str(w, this.text || "GMUPnP does not work in a browser: web pages cannot talk to the router");
            this.u32(w, 0); this.str(w, ""); this.str(w, ""); this.str(w, ""); this.str(w, ""); w.push(0);
            this.u32(w, 0); this.u32(w, 0); this.u32(w, 0); this.str(w, ""); this.str(w, ""); this.u32(w, 0); this.u32(w, 0);
            this.u32(w, 0); this.u32(w, 0);
            this.queue.push(w);
            var r = []; this.put(r, h); r.push(2); this.queue.push(r);   // release the handle
        }
        return this.no();
    },
    drain: function(ab, size) {
        if (this.queue.length === 0) return 0;
        var w = [254], n = Math.min(this.queue.length, 65535), i;
        this.u16(w, n);
        for (i = 0; i < n; i++) this.put(w, this.queue[i]);
        var u8 = new Uint8Array(ab instanceof ArrayBuffer ? ab : ab.buffer);
        if (w.length > Math.min(size, u8.length)) return -w.length;   // GML grows the buffer and asks again
        u8.set(w, 0);
        this.queue.splice(0, n);
        return w.length;
    },
    put: function(w, a) { for (var i = 0; i < a.length; i++) w.push(a[i]); },
    u16: function(w, v) { w.push(v & 255, (v >> 8) & 255); },
    u32: function(w, v) { w.push(v & 255, (v >> 8) & 255, (v >> 16) & 255, (v >>> 24) & 255); },
    str: function(w, s) { var b = new TextEncoder().encode(s); this.u32(w, b.length); this.put(w, b); w.push(0); }
};
function __EXT_NATIVE__upnp_get_version() { return 'GMUPnP 1.0.0 (browser)'; }
function __EXT_NATIVE__upnp_last_error() { return GMUPnP_web.text; }
function __EXT_NATIVE__upnp_is_supported() { return 0; }
function __EXT_NATIVE__upnp_set_options(ab, size) { return GMUPnP_web.no(); }
function __EXT_NATIVE__upnp_set_listener(ab, size) { return GMUPnP_web.no(); }
function __EXT_NATIVE__upnp_clear_listener() { return 0; }
function __EXT_NATIVE__upnp_shutdown() { return 0; }
function __EXT_NATIVE__upnp_discover(ab, size) { return GMUPnP_web.request(1, ab, size); }
function __EXT_NATIVE__upnp_get_external_ip(ab, size) { return GMUPnP_web.request(2, ab, size); }
function __EXT_NATIVE__upnp_add_port(ab, size) { return GMUPnP_web.request(3, ab, size); }
function __EXT_NATIVE__upnp_remove_port(ab, size) { return GMUPnP_web.request(4, ab, size); }
function __EXT_NATIVE__upnp_list_ports(ab, size) { return GMUPnP_web.request(5, ab, size); }
function __EXT_NATIVE__upnp_remove_all(ab, size) { return GMUPnP_web.request(6, ab, size); }
function __EXT_NATIVE__upnp_get_state() { return 0; }
function __EXT_NATIVE__upnp_get_router_type() { return 0; }
function __EXT_NATIVE__upnp_get_external_ip_cached() { return ''; }
function __EXT_NATIVE__upnp_get_local_address() { return ''; }
function __EXT_NATIVE__upnp_get_router_address() { return ''; }
function __EXT_NATIVE__upnp_get_mapping_count() { return 0; }
function __EXT_NATIVE__upnp_get_pending_count() { return 0; }
function __EXT_NATIVE__GMUPnP_invocation_handler(ab, size) { return GMUPnP_web.drain(ab, size); }
