// A tiny router inside the app, for the self-test with mode=fake (phones and machines on a real home network).
// GMUPnP is pointed at it on 127.0.0.1: igd_url for UPnP IGD, gateway 127.0.0.1 for PCP and NAT-PMP. Then GMUPnP sends
// no search and asks nothing of the real router: every packet stays on this device. It speaks just enough of each:
// UPnP IGD (HTTP + SOAP on a raw TCP server), PCP (RFC 6887) and NAT-PMP (RFC 6886) on UDP port 5351.
// obj_app's Async - Networking event passes every network event to fake_router_async().

#macro FAKE_WAN "11.22.33.44"
#macro FAKE_PMP_PORT 5351
#macro FAKE_IGD_NS "urn:schemas-upnp-org:service:WANIPConnection:1"

global.fake = undefined;

/// Starts the fake router. Returns true when both its HTTP server and its UDP port are open.
function fake_router_start() {
    var F = { http: -1, udp: -1, port: 0, parts: {}, maps: [], t0: current_time, http_requests: 0, udp_packets: 0, other_ip: "" };
    for (var p = 47700; p < 47720 && F.http < 0; p++) {
        F.http = network_create_server_raw(network_socket_tcp, p, 8);
        if (F.http >= 0) F.port = p;
    }
    F.udp = network_create_socket_ext(network_socket_udp, FAKE_PMP_PORT);
    global.fake = F;
    return F.http >= 0 && F.udp >= 0;
}

function fake_router_stop() {
    var F = global.fake;
    if (is_undefined(F)) return;
    if (F.http >= 0) network_destroy(F.http);
    if (F.udp >= 0) network_destroy(F.udp);
    global.fake = undefined;
}

function fake_router_igd_url() {
    return "http://127.0.0.1:" + string(global.fake.port) + "/rootDesc.xml";
}

/// From the Async - Networking event.
function fake_router_async() {
    var F = global.fake;
    if (is_undefined(F)) return;
    var t = async_load[? "type"], sock = async_load[? "id"];
    if (t == network_type_connect || t == network_type_disconnect) {
        F.parts[$ string(async_load[? "socket"])] = "";
        return;
    }
    if (t != network_type_data) return;
    var ip = async_load[? "ip"];
    if (!is_undefined(ip) && ip != "127.0.0.1" && ip != "::ffff:127.0.0.1" && ip != "::1") F.other_ip = string(ip);
    if (sock == F.udp) {
        fake_router_udp(F, async_load[? "buffer"], async_load[? "size"], ip, async_load[? "port"]);
        return;
    }
    // HTTP: keep the parts until the head and the whole body (Content-Length) are in
    var key = string(sock);
    var text = (F.parts[$ key] ?? "") + fake_buffer_text(async_load[? "buffer"], async_load[? "size"]);
    var head_end = string_pos("\r\n\r\n", text);
    if (head_end == 0) {
        F.parts[$ key] = text;
        return;
    }
    var head = string_copy(text, 1, head_end - 1), body = string_delete(text, 1, head_end + 3);
    if (string_byte_length(body) < fake_num(fake_header(head, "content-length"))) {
        F.parts[$ key] = text;
        return;
    }
    F.parts[$ key] = "";
    fake_http_answer(F, sock, head, body);
}

// ---- UPnP IGD -------------------------------------------------------------------------------------------------------

function fake_http_answer(F, sock, head, body) {
    F.http_requests++;
    var first = string_split(string_copy(head, 1, string_pos("\r\n", head + "\r\n") - 1), " ");
    var verb = first[0], path = array_length(first) > 1 ? first[1] : "/";
    if (verb == "GET" && path == "/rootDesc.xml") {
        fake_http_send(sock, 200, fake_root_desc());
        return;
    }
    if (verb == "POST" && path == "/ctl/IPConn") {
        var action = string_replace_all(fake_header(head, "soapaction"), "\"", "");
        fake_soap(F, sock, string_delete(action, 1, string_pos("#", action)), body);
        return;
    }
    fake_http_send(sock, 404, "");
}

function fake_http_send(sock, code, body) {
    var status = code == 200 ? "200 OK" : (code == 500 ? "500 Internal Server Error" : "404 Not Found");
    var text = "HTTP/1.1 " + status + "\r\nContent-Type: text/xml; charset=\"utf-8\"\r\nConnection: close\r\n"
        + "Server: GMUPnP-test/1.0 UPnP/1.1\r\nContent-Length: " + string(string_byte_length(body)) + "\r\n\r\n" + body;
    var n = string_byte_length(text), b = buffer_create(n, buffer_fixed, 1);
    buffer_write(b, buffer_text, text);
    network_send_raw(sock, b, n);
    buffer_delete(b);
}

function fake_service(type, id, name) {
    return "<service><serviceType>urn:schemas-upnp-org:service:" + type + "</serviceType><serviceId>urn:upnp-org:serviceId:" + id
        + "</serviceId><controlURL>/ctl/" + name + "</controlURL><eventSubURL>/evt/" + name + "</eventSubURL><SCPDURL>/" + name
        + ".xml</SCPDURL></service>";
}

function fake_root_desc() {
    return "<?xml version=\"1.0\"?>\r\n<root xmlns=\"urn:schemas-upnp-org:device-1-0\"><specVersion><major>1</major><minor>0</minor></specVersion>"
        + "<device><deviceType>urn:schemas-upnp-org:device:InternetGatewayDevice:1</deviceType>"
        + "<friendlyName>GMUPnP Test Router (inside the app)</friendlyName><manufacturer>GMUPnP</manufacturer><modelName>test</modelName>"
        + "<UDN>uuid:6d4f0b3e-0000-4000-8000-000000000001</UDN><serviceList>" + fake_service("Layer3Forwarding:1", "L3Forwarding1", "L3F") + "</serviceList>"
        + "<deviceList><device><deviceType>urn:schemas-upnp-org:device:WANDevice:1</deviceType><friendlyName>WAN</friendlyName>"
        + "<UDN>uuid:6d4f0b3e-0000-4000-8000-000000000002</UDN><serviceList>" + fake_service("WANCommonInterfaceConfig:1", "WANCommonIFC1", "CmnIfCfg") + "</serviceList>"
        + "<deviceList><device><deviceType>urn:schemas-upnp-org:device:WANConnectionDevice:1</deviceType><friendlyName>WAN connection</friendlyName>"
        + "<UDN>uuid:6d4f0b3e-0000-4000-8000-000000000003</UDN><serviceList>" + fake_service("WANIPConnection:1", "WANIPConn1", "IPConn") + "</serviceList>"
        + "</device></deviceList></device></deviceList></device></root>";
}

function fake_soap(F, sock, action, body) {
    var out = "", i, m, proto = fake_arg(body, "NewProtocol"), ext = fake_num(fake_arg(body, "NewExternalPort"));
    switch (action) {
        case "GetExternalIPAddress":
            out = "<NewExternalIPAddress>" + FAKE_WAN + "</NewExternalIPAddress>";
            break;
        case "GetStatusInfo":
            out = "<NewConnectionStatus>Connected</NewConnectionStatus><NewLastConnectionError>ERROR_NONE</NewLastConnectionError><NewUptime>100</NewUptime>";
            break;
        case "AddPortMapping":
            if (ext == 0) return fake_fault(sock, 716, "WildCardNotPermittedInExtPort");
            i = fake_find(F, proto, ext);
            m = { proto: proto, ext: ext, inside: fake_num(fake_arg(body, "NewInternalPort")), client: fake_arg(body, "NewInternalClient"),
                  desc: fake_arg(body, "NewPortMappingDescription"), lease: fake_num(fake_arg(body, "NewLeaseDuration")) };
            if (i >= 0 && F.maps[i].client != m.client) return fake_fault(sock, 718, "ConflictInMappingEntry");
            if (i >= 0) F.maps[i] = m; else array_push(F.maps, m);
            break;
        case "DeletePortMapping":
            i = fake_find(F, proto, ext);
            if (i < 0) return fake_fault(sock, 714, "NoSuchEntryInArray");
            array_delete(F.maps, i, 1);
            break;
        case "GetGenericPortMappingEntry":
            i = fake_num(fake_arg(body, "NewPortMappingIndex"));
            if (i >= array_length(F.maps)) return fake_fault(sock, 713, "SpecifiedArrayIndexInvalid");
            out = fake_entry(F.maps[i], true);
            break;
        case "GetSpecificPortMappingEntry":
            i = fake_find(F, proto, ext);
            if (i < 0) return fake_fault(sock, 714, "NoSuchEntryInArray");
            out = fake_entry(F.maps[i], false);
            break;
        default:
            return fake_fault(sock, 401, "Invalid Action");
    }
    fake_http_send(sock, 200, "<?xml version=\"1.0\"?>\r\n<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" "
        + "s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body><u:" + action + "Response xmlns:u=\"" + FAKE_IGD_NS + "\">"
        + out + "</u:" + action + "Response></s:Body></s:Envelope>");
}

function fake_entry(m, whole) {
    var t = whole ? "<NewRemoteHost></NewRemoteHost><NewExternalPort>" + string(m.ext) + "</NewExternalPort><NewProtocol>" + m.proto + "</NewProtocol>" : "";
    return t + "<NewInternalPort>" + string(m.inside) + "</NewInternalPort><NewInternalClient>" + m.client + "</NewInternalClient>"
        + "<NewEnabled>1</NewEnabled><NewPortMappingDescription>" + m.desc + "</NewPortMappingDescription><NewLeaseDuration>"
        + string(m.lease) + "</NewLeaseDuration>";
}

function fake_fault(sock, code, words) {
    fake_http_send(sock, 500, "<?xml version=\"1.0\"?>\r\n<s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" "
        + "s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\"><s:Body><s:Fault><faultcode>s:Client</faultcode>"
        + "<faultstring>UPnPError</faultstring><detail><UPnPError xmlns=\"urn:schemas-upnp-org:control-1-0\"><errorCode>" + string(code)
        + "</errorCode><errorDescription>" + words + "</errorDescription></UPnPError></detail></s:Fault></s:Body></s:Envelope>");
}

// ---- PCP and NAT-PMP ------------------------------------------------------------------------------------------------

function fake_router_udp(F, buf, size, ip, port) {
    F.udp_packets++;
    if (size < 2) return;
    var ver = buffer_peek(buf, 0, buffer_u8), op = buffer_peek(buf, 1, buffer_u8), epoch = (current_time - F.t0) div 1000;
    var out, proto, inside, ext, life, i;
    if (ver == 0) {
        // NAT-PMP: 0 = outside address, 1 = map UDP, 2 = map TCP
        if (op == 0) {
            out = buffer_create(12, buffer_fixed, 1);
            fake_put8s(out, [0, 128]); fake_put16(out, 0); fake_put32(out, epoch); fake_put8s(out, [11, 22, 33, 44]);
        } else if ((op == 1 || op == 2) && size >= 12) {
            proto = op == 1 ? "UDP" : "TCP";
            inside = fake_get16(buf, 4); ext = fake_get16(buf, 6); life = fake_get32(buf, 8);
            i = fake_find_inside(F, proto, inside);
            if (life == 0) {
                if (i >= 0) array_delete(F.maps, i, 1);
                ext = 0;
            } else {
                if (ext == 0) ext = inside;
                if (i >= 0) array_delete(F.maps, i, 1);
                array_push(F.maps, { proto: proto, ext: ext, inside: inside, client: "127.0.0.1", desc: "NAT-PMP", lease: life });
            }
            out = buffer_create(16, buffer_fixed, 1);
            fake_put8s(out, [0, 128 + op]); fake_put16(out, 0); fake_put32(out, epoch); fake_put16(out, inside); fake_put16(out, ext); fake_put32(out, life);
        } else {
            out = buffer_create(8, buffer_fixed, 1);
            fake_put8s(out, [0, 128 + op]); fake_put16(out, 5); fake_put32(out, epoch);  // 5: unsupported opcode
        }
    } else if (ver == 2 && size >= 24) {
        // PCP: 0 = ANNOUNCE, 1 = MAP (lifetime 0 removes)
        op = op & 127;
        life = fake_get32(buf, 4);
        if (op == 1 && size >= 60) {
            proto = buffer_peek(buf, 36, buffer_u8) == 6 ? "TCP" : "UDP";
            inside = fake_get16(buf, 40); ext = fake_get16(buf, 42);
            i = fake_find_inside(F, proto, inside);
            if (life == 0) {
                if (i >= 0) { ext = F.maps[i].ext; array_delete(F.maps, i, 1); }
            } else {
                if (ext == 0) ext = inside;
                if (i >= 0) array_delete(F.maps, i, 1);
                array_push(F.maps, { proto: proto, ext: ext, inside: inside, client: "127.0.0.1", desc: "PCP", lease: life });
            }
            out = buffer_create(60, buffer_fixed, 1);
            fake_pcp_head(out, op, 0, life, epoch);
            buffer_copy(buf, 24, 12, out, 24);  // the nonce
            buffer_seek(out, buffer_seek_start, 36);
            fake_put8s(out, [buffer_peek(buf, 36, buffer_u8), 0, 0, 0]); fake_put16(out, inside); fake_put16(out, ext);
            fake_put8s(out, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 255, 11, 22, 33, 44]);
        } else {
            out = buffer_create(24, buffer_fixed, 1);
            fake_pcp_head(out, op, op == 0 ? 0 : 4, 0, epoch);  // 4: unsupported opcode
        }
    } else return;
    network_send_udp_raw(F.udp, ip, port, out, buffer_get_size(out));
    buffer_delete(out);
}

function fake_pcp_head(b, op, result, life, epoch) {
    buffer_seek(b, buffer_seek_start, 0);
    fake_put8s(b, [2, 128 + op, 0, result]); fake_put32(b, life); fake_put32(b, epoch);
    fake_put8s(b, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
}

// ---- small helpers --------------------------------------------------------------------------------------------------

function fake_find(F, proto, ext) {
    for (var i = 0; i < array_length(F.maps); i++) if (F.maps[i].proto == proto && F.maps[i].ext == ext) return i;
    return -1;
}

function fake_find_inside(F, proto, inside) {
    for (var i = 0; i < array_length(F.maps); i++) if (F.maps[i].proto == proto && F.maps[i].inside == inside) return i;
    return -1;
}

function fake_buffer_text(buf, size) {
    var b = buffer_create(size + 1, buffer_fixed, 1);
    buffer_copy(buf, 0, size, b, 0);
    buffer_poke(b, size, buffer_u8, 0);
    var s = buffer_peek(b, 0, buffer_string);
    buffer_delete(b);
    return s;
}

function fake_header(head, name) {
    var key = "\r\n" + name + ":", at = string_pos(key, string_lower(head));
    if (at == 0) return "";
    var rest = string_delete(head, 1, at + string_length(key) - 1), e = string_pos("\r\n", rest);
    if (e > 0) rest = string_copy(rest, 1, e - 1);
    return string_trim(rest);
}

function fake_arg(body, name) {
    var a = string_pos("<" + name + ">", body);
    if (a == 0) return "";
    var rest = string_delete(body, 1, a + string_length(name) + 1), e = string_pos("</", rest);
    return e > 0 ? string_copy(rest, 1, e - 1) : "";
}

function fake_num(s) {
    s = string_digits(s);
    return s == "" ? 0 : real(s);
}

function fake_put8s(b, bytes) {
    for (var i = 0; i < array_length(bytes); i++) buffer_write(b, buffer_u8, bytes[i]);
}

function fake_put16(b, v) {
    buffer_write(b, buffer_u8, (v >> 8) & 255);
    buffer_write(b, buffer_u8, v & 255);
}

function fake_put32(b, v) {
    fake_put16(b, (v >> 16) & 65535);
    fake_put16(b, v & 65535);
}

function fake_get16(b, at) {
    return (buffer_peek(b, at, buffer_u8) << 8) | buffer_peek(b, at + 1, buffer_u8);
}

function fake_get32(b, at) {
    return (fake_get16(b, at) << 16) | fake_get16(b, at + 2);
}
