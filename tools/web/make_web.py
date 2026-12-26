"""Makes extensions/GMUPnP/GMUPnP.js from the functions extgen declared in GMUPnP.yy (run by tools/sync_yy.py).

A web page cannot send the router's UDP and multicast packets, so in a browser every function of GMUPnP answers
NotSupported. The requests still call their callback once (with error NotSupported), so a game's code paths are the same
everywhere. extgen has no web target: this file speaks extgen's wire format itself (like GMWebRTC.js) and hands the
callbacks to ExtensionCore's dispatcher through __EXT_NATIVE__GMUPnP_invocation_handler."""
import json, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parents[2]
EXT = ROOT / 'source/GMUPnP_gml/extensions/GMUPnP'
WHY = 'GMUPnP does not work in a browser: web pages cannot talk to the router'
NOT_SUPPORTED = -2
# request -> UpnpResultKind
KINDS = {'discover': 1, 'get_external_ip': 2, 'add_port': 3, 'remove_port': 4, 'list_ports': 5, 'remove_all': 6}
# the GML codec number of UpnpResult: its place in __GMUPnP_get_decoders (UpnpOptions, UpnpMapping, UpnpResult)
api = (ROOT / 'source/GMUPnP_gml/scripts/GMUPnP_API/GMUPnP_API.gml').read_text(encoding='utf-8')
decoders = re.search(r'__decoders__ = \[(.*?)\]', api, re.S).group(1)
names = [n.strip() for n in decoders.split(',') if n.strip()]
CODEC_RESULT = names.index('__UpnpResult_decode')

d = json.loads(re.sub(r',(\s*[}\]])', r'\1', (EXT / 'GMUPnP.yy').read_text(encoding='utf-8')))
funcs = d['files'][0]['functions']


def body(f):
    short = f['externalName'].replace('__EXT_NATIVE__', '')
    n = len(f['args'])
    sig = ', '.join('ab' if i == 0 else 'size' for i in range(n))
    if short == 'GMUPnP_invocation_handler':
        b = 'return GMUPnP_web.drain(ab, size);'
    elif short.replace('upnp_', '') in KINDS:
        b = 'return GMUPnP_web.request(%d, ab, size);' % KINDS[short.replace('upnp_', '')]
    elif short == 'upnp_get_version':
        b = "return 'GMUPnP 1.0.0 (browser)';"
    elif short == 'upnp_last_error':
        b = 'return GMUPnP_web.text;'
    elif short in ('upnp_is_supported', 'upnp_get_state', 'upnp_get_router_type', 'upnp_get_mapping_count', 'upnp_get_pending_count',
                   'upnp_shutdown', 'upnp_clear_listener'):
        b = 'return 0;'
    elif f['returnType'] == 1:
        b = "return '';"
    else:
        b = 'return GMUPnP_web.no();'
    return 'function %s(%s) { %s }' % (f['externalName'], sig, b)


out = '''// Made by tools/web/make_web.py: in a browser every function of GMUPnP answers NotSupported (%d); requests still call
// their callback once, with that error.
var GMUPnP_web = {
    text: "",
    queue: [],
    no: function() { this.text = "%s"; return %d; },
    // a request: its callback handle is the last 8 bytes of the argument buffer
    request: function(kind, ab, size) {
        var u8 = new Uint8Array(ab instanceof ArrayBuffer ? ab : ab.buffer);
        if (size >= 8 && size <= u8.length) {
            var h = Array.prototype.slice.call(u8, size - 8, size), w = [];
            this.put(w, h); w.push(1, 254); this.u16(w, 1); w.push(249); this.u32(w, %d);   // execute(UpnpResult)
            this.u32(w, kind); this.u32(w, 0); w.push(0); this.u32(w, %d >>> 0); this.str(w, this.text || "%s");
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
''' % (NOT_SUPPORTED, WHY, NOT_SUPPORTED, CODEC_RESULT, NOT_SUPPORTED, WHY) + '\n'.join(body(f) for f in funcs) + '\n'
(EXT / 'GMUPnP.js').write_text(out, encoding='utf-8', newline='\n')
print('GMUPnP.js: %d functions, codec %d' % (len(funcs), CODEC_RESULT))
