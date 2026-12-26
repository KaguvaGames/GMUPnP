// The demo: find the router, read the outside address, open and close ports, list what the router has open.
// Every button sends one request; the answers arrive as UpnpResult structs a frame or more later and are shown in the
// log on the right. The status panel on the left reads the extension's cached state every frame.

#macro DEMO_SMALL 0.4  // scales of the one font: small text
#macro DEMO_MID 0.55
#macro DEMO_UDP 27015
#macro DEMO_TCP 27016

/// Whether a switch is on: environment GMUPNP_<NAME>=1, the argument -name, name=1 in a browser's address, or the
/// word in an included file demo_switches.txt.
function demo_switch(name) {
    var i, t;
    if (os_browser == browser_not_a_browser) if (environment_get_variable("GMUPNP_" + string_upper(name)) != "") return true;
    for (i = 0; i <= parameter_count(); i++) {
        t = parameter_string(i);
        if (t == "-" + name || string_pos(name + "=", t) > 0) return true;
    }
    var words = demo_switch_words();
    for (i = 0; i < array_length(words); i++) {
        if (words[i] == name || string_pos(name + "=", words[i]) == 1) return true;
    }
    return false;
}

/// The value of a setting: environment GMUPNP_<NAME>, the argument name=value, or the word name=value in
/// demo_switches.txt. "" when not given.
function demo_value(name) {
    var i, t;
    if (os_browser == browser_not_a_browser) {
        t = environment_get_variable("GMUPNP_" + string_upper(name));
        if (t != "") return t;
    }
    for (i = 0; i <= parameter_count(); i++) {
        t = parameter_string(i);
        if (string_pos(name + "=", t) == 1) return string_delete(t, 1, string_length(name) + 1);
        if (string_pos("-" + name + "=", t) == 1) return string_delete(t, 1, string_length(name) + 2);
    }
    var words = demo_switch_words();
    for (i = 0; i < array_length(words); i++) {
        if (string_pos(name + "=", words[i]) == 1) return string_delete(words[i], 1, string_length(name) + 1);
    }
    return "";
}

/// The words of the included file demo_switches.txt, if there is one.
function demo_switch_words() {
    if (os_browser != browser_not_a_browser || !file_exists("demo_switches.txt")) return [];
    var b = buffer_load("demo_switches.txt"), text = buffer_read(b, buffer_text);
    buffer_delete(b);
    text = string_replace_all(string_replace_all(string_replace_all(text, "\r", " "), "\n", " "), "\t", " ");
    var parts = string_split(text, " ", true);
    return parts;
}

/// The demo's options from the settings (see demo_value). Without any, the defaults: every kind of router, found by
/// asking the network.
function demo_options() {
    var o = new UpnpOptions(), v;
    v = demo_value("igd_url"); if (v != "") o.igd_url = v;
    v = demo_value("internal_client"); if (v != "") o.internal_client = v;
    v = demo_value("gateway"); if (v != "") o.gateway = v;
    v = demo_value("router_types"); if (v != "") o.router_types = real(v);
    return o;
}

/// Starts the demo. `options`: apply demo_options() (the autotest sets its own).
function demo_begin(shots, options = true) {
    global.demo = {
        shots: shots, buttons: [], log: [], pressed: 0, answers: 0, ok_count: 0, last: undefined, mappings: [],
        listed: false, frame: 0, udp_out: 0, tcp_out: 0, events: 0
    };
    if (options) upnp_set_options(demo_options());
    upnp_set_listener(function(r) {
        global.demo.events++;
        demo_note(r);
    });
    demo_buttons();
}

/// The callback of every button: notes the answer.
function demo_answer(r) {
    var D = global.demo;
    D.answers++;
    if (r.success) D.ok_count++;
    D.last = r;
    if (r.kind == UpnpResultKind.ListPorts && r.success) {
        D.mappings = r.mappings;
        D.listed = true;
    }
    if (r.kind == UpnpResultKind.AddPort && r.success) {
        if (r.protocol == UpnpProtocol.Udp) D.udp_out = r.external_port; else D.tcp_out = r.external_port;
    }
    demo_note(r);
}

function demo_kind_name(k) {
    return ["", "find router", "outside address", "open port", "close port", "list ports", "close all", "renewed",
        "renew failed", "lost"][k];
}

function demo_error_name(e) {
    return ["ok", "invalid argument", "not supported", "busy", "no router", "refused", "conflict", "not found", "timeout",
        "failed", "cancelled"][-e];
}

/// A line in the log for a result.
function demo_note(r) {
    var D = global.demo, t = demo_kind_name(r.kind) + ": ";
    if (r.success) {
        switch (r.kind) {
            case UpnpResultKind.Discover: t += demo_router_name(r.router_type) + " at " + r.router_address + ", outside " + r.external_ip; break;
            case UpnpResultKind.ExternalIp: t += r.external_ip; break;
            case UpnpResultKind.AddPort:
            case UpnpResultKind.Renewed:
                t += demo_protocol_name(r.protocol) + " " + string(r.external_port) + " -> " + r.internal_client + ":" + string(r.internal_port) + " for " + string(r.lifetime) + " s"; break;
            case UpnpResultKind.RemovePort: t += demo_protocol_name(r.protocol) + " " + string(r.external_port) + " closed"; break;
            case UpnpResultKind.ListPorts: t += string(r.count) + " open"; break;
            case UpnpResultKind.RemoveAll: t += string(r.count) + " closed"; break;
            default: t += "ok";
        }
        if (r.message != "") t += " (" + r.message + ")";
    } else t += demo_error_name(r.error) + ": " + r.message;
    t += "  [" + string(r.elapsed_ms) + " ms]";
    array_push(D.log, { text: t, good: r.success });
    if (array_length(D.log) > 14) array_delete(D.log, 0, 1);
    show_debug_message("[gmupnp] demo " + t);
}

function demo_router_name(t) {
    return ["none", "UPnP IGD", "PCP", "NAT-PMP"][t];
}

function demo_protocol_name(p) {
    return (p == UpnpProtocol.Tcp) ? "TCP" : "UDP";
}

function demo_buttons() {
    var D = global.demo, list = [
        ["1 Find router", function() { upnp_discover(demo_answer); }],
        ["2 Outside address", function() { upnp_get_external_ip(demo_answer); }],
        ["3 Open UDP " + string(DEMO_UDP), function() { upnp_add_port(UpnpProtocol.Udp, DEMO_UDP, 0, 3600, "GMUPnP demo UDP", demo_answer); }],
        ["4 Open TCP " + string(DEMO_TCP), function() { upnp_add_port(UpnpProtocol.Tcp, DEMO_TCP, 0, 3600, "GMUPnP demo TCP", demo_answer); }],
        ["5 List ports", function() { upnp_list_ports(demo_answer); }],
        ["6 Close UDP", function() { upnp_remove_port(UpnpProtocol.Udp, global.demo.udp_out > 0 ? global.demo.udp_out : DEMO_UDP, demo_answer); }],
        ["7 Close all", function() { upnp_remove_all(demo_answer); }]
    ], i, xx = 8, w;
    D.buttons = [];
    draw_set_font(fnt_demo);
    for (i = 0; i < array_length(list); i++) {
        w = string_width(list[i][0]) * DEMO_SMALL + 24;
        array_push(D.buttons, { label: list[i][0], act: list[i][1], bx: xx, by: 8, bw: w, bh: 32 });
        xx += w + 6;
    }
}

/// Which button is at a point, -1 if none.
function demo_button_at(px, py) {
    var bs = global.demo.buttons, i, b;
    for (i = 0; i < array_length(bs); i++) {
        b = bs[i];
        if (px >= b.bx && py >= b.by && px < b.bx + b.bw && py < b.by + b.bh) return i;
    }
    return -1;
}

function demo_step() {
    var D = global.demo, i;
    D.frame++;
    if (mouse_check_button_pressed(mb_left)) {
        i = demo_button_at(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0));
        if (i >= 0) { D.buttons[i].act(); D.pressed++; }
    }
    for (i = 0; i < array_length(D.buttons); i++) {
        if (keyboard_check_pressed(ord(string(i + 1)))) { D.buttons[i].act(); D.pressed++; }
    }
    // -shots: press the buttons by themselves for the README's picture, then quit
    if (D.shots) {
        var at = [30, 150, 270, 330, 450];
        for (i = 0; i < array_length(at); i++) if (D.frame == at[i]) { D.buttons[i].act(); D.pressed++; }
        if (D.frame == 600) surface_save(application_surface, "gmupnp_shot.png");
        if (D.frame == 610) game_end();
    }
}

/// Text in the demo's one font (baked at 40 px) at a scale; with `width`, scaled down further to fit it.
function demo_say(xx, yy, text, sc, width = 0) {
    var s = sc;
    if (width > 0) s = min(sc, width / max(1, string_width(text)));
    draw_text_transformed(xx, yy + (sc - s) * string_height("0") / 2, text, s, s, 0);
}

function demo_draw() {
    var D = global.demo, i, b, yy;
    draw_clear(#1d2430);
    draw_set_font(fnt_demo);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    for (i = 0; i < array_length(D.buttons); i++) {
        b = D.buttons[i];
        draw_set_colour(#3a4456);
        draw_rectangle(b.bx, b.by, b.bx + b.bw, b.by + b.bh, false);
        draw_set_colour(c_white);
        draw_set_halign(fa_center);
        demo_say(b.bx + b.bw / 2, b.by + 5, b.label, DEMO_SMALL);
        draw_set_halign(fa_left);
    }
    // status, read from the extension every frame
    var st = upnp_get_state(), rt = upnp_get_router_type(), ip = upnp_get_external_ip_cached();
    var states = ["idle", "searching...", "ready", "no router found"];
    draw_set_colour(#7f8ba0);
    demo_say(24, 60, "router", DEMO_SMALL);
    draw_set_colour(st == UpnpState.Ready ? #9fd3a8 : (st == UpnpState.NoRouter ? #f08a7a : c_white));
    demo_say(24, 80, states[st] + (rt != UpnpRouterType.None ? ": " + demo_router_name(rt) : ""), DEMO_MID, 560);
    draw_set_colour(#7f8ba0);
    demo_say(24, 124, "outside address", DEMO_SMALL);
    draw_set_colour(#ffd75e);
    demo_say(24, 144, ip != "" ? ip : "-", 1, 560);
    draw_set_colour(#b8c4d8);
    yy = 206;
    demo_say(24, yy, "router at " + (upnp_get_router_address() != "" ? upnp_get_router_address() : "-") + "   this device " + (upnp_get_local_address() != "" ? upnp_get_local_address() : "-"), DEMO_SMALL, 560);
    demo_say(24, yy + 22, "ports this game opened: " + string(upnp_get_mapping_count()) + "   requests waiting: " + string(upnp_get_pending_count()) + "   renewals: " + string(D.events), DEMO_SMALL, 560);
    if (!is_undefined(D.last) && D.last.router_name != "") demo_say(24, yy + 44, D.last.router_name, DEMO_SMALL, 560);
    if (!is_undefined(D.last) && D.last.double_nat) {
        draw_set_colour(#f0c27a);
        demo_say(24, yy + 66, "double NAT: players outside may still not reach you", DEMO_SMALL, 560);
    }
    // the router's list
    draw_set_colour(#7f8ba0);
    demo_say(24, 310, D.listed ? "the router's open ports (" + string(array_length(D.mappings)) + ")" : "press List ports to see the router's open ports", DEMO_SMALL, 560);
    for (i = 0; i < min(12, array_length(D.mappings)); i++) {
        var m = D.mappings[i];
        draw_set_colour(m.mine ? #9fd3a8 : #b8c4d8);
        demo_say(24, 334 + i * 22, demo_protocol_name(m.protocol) + " " + string(m.external_port) + " -> " + m.internal_client + ":" + string(m.internal_port)
            + "  " + m.description + (m.mine ? "  (this game)" : ""), DEMO_SMALL, 560);
    }
    // the log of answers
    draw_set_colour(#242d3b);
    draw_rectangle(600, 56, 1264, 610, false);
    draw_set_colour(#7f8ba0);
    demo_say(612, 62, "answers", DEMO_SMALL);
    for (i = 0; i < array_length(D.log); i++) {
        draw_set_colour(D.log[i].good ? #c8d4e8 : #f08a7a);
        demo_say(612, 88 + i * 36, D.log[i].text, DEMO_SMALL, 640);
    }
    draw_set_colour(#7f8ba0);
    demo_say(24, 640, upnp_get_version(), DEMO_SMALL, 1230);
    demo_say(24, 666, "Keys 1-7 press the buttons. Ports this game opened close when it ends. Uses GMUPnP by Kaguva Games.", DEMO_SMALL, 1230);
}
