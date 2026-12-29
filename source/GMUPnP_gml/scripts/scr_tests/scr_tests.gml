// The self-test of GMUPnP. It runs with GMUPNP_AUTOTEST=1, the argument -autotest, ?autotest=1 in a browser, or the
// word autotest in an included file demo_switches.txt. The log (gmupnp_log.txt) ends with RESULT=PASS or RESULT=FAIL.
//
// Without a router to test against (the default) it checks everything that needs no router: argument checks, the
// NoRouter answer (asking only 127.0.0.1, so no real router is ever contacted), the queue limit and shutdown.
// With mode=router (the Linux test inside the simulated network of tools/linux/router_sim.sh) it then runs a whole round
// of discovery, outside address, two mappings, listing and removal with each kind of router: UPnP IGD, PCP and NAT-PMP.
// With mode=tunnel (other platforms, through an SSH tunnel to the same simulated router) it runs the IGD round with
// igd_url and internal_client. Both leave one mapping open for upnp_shutdown to remove when the game ends; the harness
// then checks the router. With mode=fake (phones, and any machine on a real home network) it runs the rounds of all three
// kinds against the small router of scr_fake_router inside the app on 127.0.0.1: every option names that address, so
// GMUPnP sends no search and never asks the real router anything. Values come from GMUPNP_<NAME> environment variables
// or name=value words in demo_switches.txt: mode, igd_url, internal_client, expect_ip.

#macro TEST_UDP 27015
#macro TEST_TCP 27016
#macro TEST_TCP_OUT 37016
#macro TEST_FINAL 27999

function test_web() {
    return os_browser != browser_not_a_browser;
}

function test_log(line) {
    array_push(global.test.lines, line);
    show_debug_message("[gmupnp] " + line);
    if (test_web()) return;
    var f = file_text_open_append("gmupnp_log.txt");  // at once: a crash must not take the log with it
    file_text_write_string(f, line);
    file_text_writeln(f);
    file_text_close(f);
}

function test_ok(good, what) {
    if (good) {
        global.test.pass++;
        return true;
    }
    global.test.fail++;
    if (global.test.fail <= 80) test_log("FAIL " + global.test.title + ": " + what);
    return false;
}

/// Equal: numbers of any kind (enums are int64, struct fields int32, returns real) by value, the rest by type and value.
function test_same(a, b, what) {
    var same = (is_numeric(a) && is_numeric(b)) ? (a == b) : (typeof(a) == typeof(b) && a == b);
    return test_ok(same, what + ": " + string(a) + " (" + typeof(a) + "), expected " + string(b) + " (" + typeof(b) + ")");
}

function test_save_text(file, text) {
    if (test_web()) {
        http_request("/save?name=" + file, "POST", ds_map_create(), text);
        return;
    }
    var b = buffer_create(string_byte_length(text) + 1, buffer_grow, 1);
    buffer_write(b, buffer_text, text);
    buffer_save(b, file);
    buffer_delete(b);
}

/// One line about a result, for the log.
function test_describe(r) {
    var t = "kind " + string(r.kind) + " request " + string(r.request) + (r.success ? " ok" : " error " + string(r.error));
    if (r.message != "") t += " '" + r.message + "'";
    if (r.external_ip != "") t += " ip " + r.external_ip;
    if (r.external_port != 0) t += " port " + string(r.external_port) + "->" + r.internal_client + ":" + string(r.internal_port);
    return t + " in " + string(r.elapsed_ms) + " ms";
}

/// The callback of every request in the test: keeps the result for the step's check.
function test_cb(r) {
    global.test.got = r;
}

/// Options that keep every request on this computer: only PCP/NAT-PMP, asked at 127.0.0.1.
function test_options_offline(timeout) {
    var o = new UpnpOptions();
    o.router_types = UpnpRouterTypeMask.Pcp | UpnpRouterTypeMask.NatPmp;
    o.gateway = "127.0.0.1";
    o.timeout_ms = timeout;
    return o;
}

/// Options for a round against the simulated router.
function test_options_router(mask) {
    var T = global.test, o = new UpnpOptions();
    o.router_types = mask;
    o.timeout_ms = 2000;
    o.auto_renew = true;
    if (T.mode == "fake") {
        // only the router inside the app: an igd_url means no SSDP search, a gateway means PCP / NAT-PMP ask only it
        o.igd_url = fake_router_igd_url();
        o.gateway = "127.0.0.1";
        return o;
    }
    if (T.igd_url != "") o.igd_url = T.igd_url;
    if (T.client != "") o.internal_client = T.client;
    return o;
}

// ---- the queue of steps ---------------------------------------------------------------------------------------------
// A step's `start` runs once and returns true when it waits for an answer; `check` then gets the answer.

function test_add(name, start, check = undefined, ready = undefined) {
    array_push(global.test.steps, { title: name, start: start, check: check, ready: ready });
}

function test_begin() {
    global.test = {
        lines: [], pass: 0, fail: 0, steps: [], idx: 0, waiting: false, got: undefined, deadline: 0, done: false,
        quit_in: 30, title: "", t0: get_timer(), step_t0: 0, step_pass: 0, step_fail: 0,
        mode: demo_value("mode"), igd_url: demo_value("igd_url"), client: demo_value("internal_client"),
        expect_ip: demo_value("mode") == "fake" ? FAKE_WAN : demo_value("expect_ip"), answers: 0, busy: 0, cancelled: 0, accepted: 0, events: [],
        udp_out: 0, tcp_out: 0, press: 0
    };
    if (!test_web() && file_exists("gmupnp_log.txt")) file_delete("gmupnp_log.txt");
    test_log(upnp_get_version() + ", GameMaker " + GM_runtime_version + (test_web() ? ", browser" : ", os " + string(os_type))
        + (code_is_compiled() ? ", compiled" : "") + ", mode '" + global.test.mode + "'");
    if (test_web()) test_add_web();
    else {
        test_add_offline();
        if (global.test.mode == "router") {
            test_add_round(UpnpRouterTypeMask.Igd, UpnpRouterType.Igd);
            test_add_round(UpnpRouterTypeMask.Pcp, UpnpRouterType.Pcp);
            test_add_round(UpnpRouterTypeMask.NatPmp, UpnpRouterType.NatPmp);
            test_add_any_router();
        } else if (global.test.mode == "tunnel") {
            test_add_round(UpnpRouterTypeMask.Igd, UpnpRouterType.Igd);
        } else if (global.test.mode == "fake") {
            test_add_fake_start();
            test_add_round(UpnpRouterTypeMask.Igd, UpnpRouterType.Igd);
            test_add_round(UpnpRouterTypeMask.Pcp, UpnpRouterType.Pcp);
            test_add_round(UpnpRouterTypeMask.NatPmp, UpnpRouterType.NatPmp);
            test_add_any_router();
        }
    }
    test_add_demo();
    if (global.test.mode == "router" || global.test.mode == "tunnel") test_add_final();
    if (global.test.mode == "fake") test_add_fake_end();
}

function test_router_mode() {
    var m = global.test.mode;
    return m == "router" || m == "tunnel" || m == "fake";
}

/// One step a frame, or waiting for its answer.
function test_step() {
    var T = global.test, s;
    if (T.done) {
        T.quit_in--;
        if (T.quit_in == 0 && !test_web()) game_end();
        return;
    }
    if (T.waiting) {
        s = T.steps[T.idx];
        var ready = is_undefined(s.ready) ? !is_undefined(T.got) : s.ready();
        if (ready) {
            T.waiting = false;
            if (!is_undefined(s.check)) {
                if (!is_undefined(T.got)) test_log("  " + test_describe(T.got));
                s.check(T.got);
            }
            test_end_step();
        } else if (get_timer() > T.deadline) {
            T.waiting = false;
            test_ok(false, "no answer in time");
            test_end_step();
        }
        return;
    }
    if (T.idx >= array_length(T.steps)) {
        test_finish();
        return;
    }
    s = T.steps[T.idx];
    T.title = s.title;
    T.got = undefined;
    T.step_t0 = get_timer();
    T.step_pass = T.pass;
    T.step_fail = T.fail;
    if (s.start()) {
        T.waiting = true;
        T.deadline = get_timer() + 30 * 1000000;
    } else test_end_step();
}

function test_end_step() {
    var T = global.test;
    test_log(T.title + ": " + string(T.pass - T.step_pass) + " passed, " + string(T.fail - T.step_fail) + " failed, "
        + string(round((get_timer() - T.step_t0) / 1000)) + " ms");
    T.idx++;
}

function test_finish() {
    var T = global.test, i;
    test_log("RESULT=" + (T.fail == 0 ? "PASS" : "FAIL") + " passed " + string(T.pass) + " failed " + string(T.fail) + " in "
        + string(round((get_timer() - T.t0) / 1000000)) + " s");
    if (test_web()) {
        var text = "";
        for (i = 0; i < array_length(T.lines); i++) text += T.lines[i] + "\n";
        test_save_text("gmupnp_log.txt", text);
    }
    T.done = true;
}

// ---- in a browser ---------------------------------------------------------------------------------------------------

function test_add_web() {
    test_add("browser answers", function() {
        test_ok(string_pos("browser", upnp_get_version()) > 0, "version says browser: " + upnp_get_version());
        test_same(upnp_is_supported(), 0, "upnp_is_supported");
        test_same(upnp_get_state(), 0, "state");
        test_same(upnp_get_mapping_count(), 0, "mapping count");
        test_same(upnp_set_options(new UpnpOptions()), UpnpError.NotSupported, "set_options");
        test_same(upnp_discover(test_cb), UpnpError.NotSupported, "discover returns NotSupported");
        test_ok(upnp_last_error() != "", "last error says why");
        return true;
    }, function(r) {
        test_same(r.kind, UpnpResultKind.Discover, "callback kind");
        test_same(r.success, false, "callback success");
        test_same(r.error, UpnpError.NotSupported, "callback error");
        test_ok(r.message != "", "callback message");
    });
    test_add("browser add_port", function() {
        test_same(upnp_add_port(UpnpProtocol.Udp, TEST_UDP, 0, 0, "test", test_cb), UpnpError.NotSupported, "add_port");
        return true;
    }, function(r) {
        test_same(r.kind, UpnpResultKind.AddPort, "callback kind");
        test_same(r.error, UpnpError.NotSupported, "callback error");
        test_same(array_length(r.mappings), 0, "no mappings");
    });
}

// ---- needs no router ------------------------------------------------------------------------------------------------

function test_add_offline() {
    test_add("facts", function() {
        test_ok(string_pos("GMUPnP 1.0.0", upnp_get_version()) == 1, "version: " + upnp_get_version());
        test_same(upnp_is_supported(), 1, "upnp_is_supported");
        test_same(upnp_get_state(), UpnpState.Idle, "state at start");
        test_same(upnp_get_router_type(), UpnpRouterType.None, "router type at start");
        test_same(upnp_get_mapping_count(), 0, "mappings at start");
        test_same(upnp_get_pending_count(), 0, "pending at start");
        test_same(upnp_get_external_ip_cached(), "", "no outside address yet");
        return false;
    });
    test_add("option checks", function() {
        var o = new UpnpOptions();
        o.timeout_ms = 5;
        test_same(upnp_set_options(o), UpnpError.InvalidArgument, "timeout 5");
        test_ok(string_pos("timeout_ms", upnp_last_error()) > 0, "last error names timeout_ms: " + upnp_last_error());
        o = new UpnpOptions(); o.router_types = 9;
        test_same(upnp_set_options(o), UpnpError.InvalidArgument, "router_types 9");
        o = new UpnpOptions(); o.gateway = "router.lan";
        test_same(upnp_set_options(o), UpnpError.InvalidArgument, "gateway by name");
        o = new UpnpOptions(); o.igd_url = "ftp://10.0.0.1/x";
        test_same(upnp_set_options(o), UpnpError.InvalidArgument, "igd_url not http");
        o = new UpnpOptions(); o.internal_client = "300.1.1.1";
        test_same(upnp_set_options(o), UpnpError.InvalidArgument, "internal_client");
        test_same(upnp_set_options(test_options_offline(500)), UpnpError.Ok, "good options");
        test_same(upnp_last_error(), "", "last error cleared");
        test_same(upnp_set_options(undefined), UpnpError.Ok, "no options = defaults");
        test_same(upnp_set_options(test_options_offline(500)), UpnpError.Ok, "good options again");
        test_same(upnp_set_listener(function(r) { array_push(global.test.events, r); }), UpnpError.Ok, "listener");
        return false;
    });
    test_add("bad protocol", function() {
        test_same(upnp_add_port(9, TEST_UDP, 0, 0, "x", test_cb), UpnpError.InvalidArgument, "protocol 9");
        return true;
    }, function(r) {
        test_same(r.kind, UpnpResultKind.AddPort, "kind");
        test_same(r.request, 0, "request 0 for a refused call");
        test_same(r.error, UpnpError.InvalidArgument, "error");
    });
    test_add("bad port", function() {
        test_same(upnp_add_port(UpnpProtocol.Tcp, 70000, 0, 0, "x", test_cb), UpnpError.InvalidArgument, "port 70000");
        return true;
    }, function(r) { test_same(r.error, UpnpError.InvalidArgument, "error"); });
    test_add("bad lifetime", function() {
        test_same(upnp_add_port(UpnpProtocol.Tcp, 5000, 0, -1, "x", test_cb), UpnpError.InvalidArgument, "lifetime -1");
        return true;
    }, function(r) { test_same(r.error, UpnpError.InvalidArgument, "error"); });
    test_add("bad remove", function() {
        test_same(upnp_remove_port(UpnpProtocol.Udp, 0, test_cb), UpnpError.InvalidArgument, "port 0");
        return true;
    }, function(r) { test_same(r.kind, UpnpResultKind.RemovePort, "kind"); test_same(r.error, UpnpError.InvalidArgument, "error"); });
    test_add("no router", function() {
        test_ok(upnp_discover(test_cb) > 0, "discover gives a request number");
        test_ok(upnp_get_pending_count() >= 1, "one pending");
        return true;
    }, function(r) {
        test_same(r.kind, UpnpResultKind.Discover, "kind");
        test_same(r.success, false, "not found");
        test_same(r.error, UpnpError.NoRouter, "NoRouter");
        test_ok(r.message != "", "a message for the player");
        test_ok(r.elapsed_ms < 3000, "fast: " + string(r.elapsed_ms) + " ms");
        test_same(upnp_get_state(), UpnpState.NoRouter, "state");
        test_same(upnp_get_router_type(), UpnpRouterType.None, "router type");
    });
    test_add("no router: add_port", function() {
        test_ok(upnp_add_port(UpnpProtocol.Udp, TEST_UDP, 0, 0, "x", test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        test_same(r.error, UpnpError.NoRouter, "NoRouter");
        test_same(upnp_get_mapping_count(), 0, "nothing kept");
    });
    // 70 requests at once: 64 wait, 6 are told Busy; upnp_shutdown then cancels the waiting ones.
    test_add("queue limit and shutdown", function() {
        var T = global.test, i, req;
        T.answers = 0; T.busy = 0; T.cancelled = 0; T.accepted = 0;
        var cb = function(r) {
            var T = global.test;
            T.answers++;
            if (r.error == UpnpError.Busy) T.busy++;
            if (r.error == UpnpError.Cancelled) T.cancelled++;
        };
        for (i = 0; i < 70; i++) {
            req = upnp_discover(cb);
            if (req > 0) T.accepted++;
        }
        test_same(T.accepted, 64, "accepted");
        test_ok(upnp_get_pending_count() >= 63, "pending " + string(upnp_get_pending_count()));
        test_same(upnp_shutdown(), 0, "shutdown");
        test_same(upnp_get_pending_count(), 0, "nothing pending after shutdown");
        test_same(upnp_get_state(), UpnpState.Idle, "idle after shutdown");
        return true;
    }, function(r) {
        var T = global.test;
        test_same(T.answers, 70, "every request answered once");
        test_same(T.busy, 6, "Busy answers");
        test_ok(T.cancelled >= 63, "Cancelled answers: " + string(T.cancelled));
        test_same(upnp_set_options(test_options_offline(500)), UpnpError.Ok, "options after shutdown");
    }, function() { return global.test.answers >= 70; });
    test_add("works again after shutdown", function() {
        test_ok(upnp_list_ports(test_cb) > 0, "accepted");
        return true;
    }, function(r) { test_same(r.kind, UpnpResultKind.ListPorts, "kind"); test_same(r.error, UpnpError.NoRouter, "NoRouter"); });
}

// ---- a round against the simulated router ---------------------------------------------------------------------------

function test_add_round(mask, kind) {
    var name = ["", "IGD", "PCP", "NAT-PMP"][kind];
    var T = global.test;
    test_add(name + ": options", method({ mask: mask }, function() {
        test_same(upnp_set_options(test_options_router(mask)), UpnpError.Ok, "set_options");
        return false;
    }));
    test_add(name + ": discover", function() {
        test_ok(upnp_discover(test_cb) > 0, "accepted");
        return true;
    }, method({ kind: kind }, function(r) {
        var T = global.test;
        test_same(r.success, true, "found");
        test_same(r.router_type, kind, "router type");
        test_ok(r.router_address != "", "router address");
        test_ok(r.local_address != "", "local address");
        if (T.expect_ip != "") test_same(r.external_ip, T.expect_ip, "outside address");
        test_same(r.double_nat, false, "not double NAT");
        if (kind == UpnpRouterType.Igd) test_ok(string_pos("GMUPnP Test Router", r.router_name) > 0, "router name: " + r.router_name);
        test_same(upnp_get_state(), UpnpState.Ready, "state");
        test_same(upnp_get_router_type(), kind, "get_router_type");
        test_same(upnp_get_external_ip_cached(), r.external_ip, "cached outside address");
        test_same(upnp_get_router_address(), r.router_address, "get_router_address");
        test_same(upnp_get_local_address(), r.local_address, "get_local_address");
    }));
    test_add(name + ": outside address", function() {
        test_ok(upnp_get_external_ip(test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        var T = global.test;
        test_same(r.success, true, "ok");
        test_same(r.kind, UpnpResultKind.ExternalIp, "kind");
        if (T.expect_ip != "") test_same(r.external_ip, T.expect_ip, "outside address");
    });
    test_add(name + ": open UDP", function() {
        test_ok(upnp_add_port(UpnpProtocol.Udp, TEST_UDP, 0, 600, "GMUPnP test UDP", test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        var T = global.test;
        test_same(r.success, true, "opened");
        test_same(r.kind, UpnpResultKind.AddPort, "kind");
        test_same(r.protocol, UpnpProtocol.Udp, "protocol");
        test_same(r.internal_port, TEST_UDP, "inside port");
        test_ok(r.external_port >= 1, "outside port " + string(r.external_port));
        test_ok(r.lifetime > 0, "lifetime " + string(r.lifetime));
        test_same(r.description, "GMUPnP test UDP", "description");
        test_same(upnp_get_mapping_count(), 1, "one mapping");
        T.udp_out = r.external_port;
    });
    test_add(name + ": open TCP", function() {
        test_ok(upnp_add_port(UpnpProtocol.Tcp, TEST_TCP, TEST_TCP_OUT, 0, "GMUPnP test TCP", test_cb) > 0, "accepted");
        return true;
    }, method({ kind: kind }, function(r) {
        var T = global.test;
        test_same(r.success, true, "opened");
        test_same(r.protocol, UpnpProtocol.Tcp, "protocol");
        test_ok(r.external_port >= 1, "outside port " + string(r.external_port));
        // lifetime 0 asks for the default: 600 s on phones, 3600 s elsewhere
        if (T.mode == "fake" || kind == UpnpRouterType.Igd)
            test_same(r.lifetime, (os_type == os_android || os_type == os_ios) ? 600 : 3600, "default lifetime");
        test_same(upnp_get_mapping_count(), 2, "two mappings");
        T.tcp_out = r.external_port;
    }));
    test_add(name + ": list", function() {
        test_ok(upnp_list_ports(test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        var T = global.test, i, m, udp = false, tcp = false;
        test_same(r.success, true, "listed");
        test_same(r.count, array_length(r.mappings), "count");
        for (i = 0; i < array_length(r.mappings); i++) {
            m = r.mappings[i];
            if (m.protocol == UpnpProtocol.Udp && m.external_port == T.udp_out && m.mine) udp = true;
            if (m.protocol == UpnpProtocol.Tcp && m.external_port == T.tcp_out && m.mine) tcp = true;
        }
        test_ok(udp, "the UDP mapping is listed as ours");
        test_ok(tcp, "the TCP mapping is listed as ours");
    });
    test_add(name + ": remove UDP", function() {
        test_ok(upnp_remove_port(UpnpProtocol.Udp, global.test.udp_out, test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        test_same(r.success, true, "removed");
        test_same(r.kind, UpnpResultKind.RemovePort, "kind");
        test_same(upnp_get_mapping_count(), 1, "one left");
    });
    test_add(name + ": remove all", function() {
        test_ok(upnp_remove_all(test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        test_same(r.success, true, "removed");
        test_same(r.count, 1, "removed one");
        test_same(upnp_get_mapping_count(), 0, "none left");
    });
    test_add(name + ": list after", function() {
        test_ok(upnp_list_ports(test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        var T = global.test, i, m, found = false;
        test_same(r.success, true, "listed");
        for (i = 0; i < array_length(r.mappings); i++) {
            m = r.mappings[i];
            if ((m.protocol == UpnpProtocol.Udp && m.external_port == T.udp_out) || (m.protocol == UpnpProtocol.Tcp && m.external_port == T.tcp_out)) found = true;
        }
        test_ok(!found, "our mappings are gone");
    });
}

/// With every kind allowed, the IGD is chosen first.
function test_add_any_router() {
    test_add("any router: discover", function() {
        var o = test_options_router(UpnpRouterTypeMask.All);
        test_same(upnp_set_options(o), UpnpError.Ok, "set_options");
        test_ok(upnp_discover(test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        test_same(r.success, true, "found");
        test_same(r.router_type, UpnpRouterType.Igd, "IGD preferred");
    });
}

/// Leaves one mapping open: upnp_shutdown, the extension's final function, must remove it as the game ends.
function test_add_final() {
    test_add("left for the final function", function() {
        test_same(upnp_set_options(test_options_router(UpnpRouterTypeMask.Igd)), UpnpError.Ok, "set_options");
        test_ok(upnp_add_port(UpnpProtocol.Udp, TEST_FINAL, 0, 3600, "GMUPnP final", test_cb) > 0, "accepted");
        return true;
    }, function(r) {
        test_same(r.success, true, "opened");
        test_log("LEFT udp " + string(r.external_port) + " for upnp_shutdown at game end");
    });
}

// ---- the demo's buttons ---------------------------------------------------------------------------------------------

/// Presses every button of the demo once, waiting for each answer. Offline it keeps the offline options.
function test_add_demo() {
    test_add("demo buttons", function() {
        var T = global.test;
        if (!test_router_mode() && !test_web()) upnp_set_options(test_options_offline(500));
        if (T.mode == "fake") upnp_set_options(test_options_router(UpnpRouterTypeMask.All));
        // through the tunnel only the IGD: PCP and NAT-PMP would ask this computer's real router
        if (T.mode == "router") upnp_set_options(test_options_router(UpnpRouterTypeMask.All));
        if (T.mode == "tunnel") upnp_set_options(test_options_router(UpnpRouterTypeMask.Igd));
        demo_begin(false, false);
        T.press = 0;
        return true;
    }, function(r) {
        var D = global.demo;
        test_same(D.pressed, array_length(D.buttons), "every button pressed");
        test_same(D.answers, D.pressed, "an answer for each");
        test_ok(array_length(D.log) >= D.pressed, "a log line for each");
        if (test_router_mode()) test_ok(D.ok_count >= 5, "router buttons succeeded: " + string(D.ok_count));
        // offline only "Close all" succeeds: nothing was open
        else test_ok(D.ok_count <= 1 || test_web(), "offline: nothing else succeeds: " + string(D.ok_count));
    }, function() {
        // press the next button when the last one has its answer
        var T = global.test, D = global.demo;
        demo_step();
        if (D.answers < D.pressed) return false;
        if (T.press >= array_length(D.buttons)) return true;
        D.buttons[T.press].act();
        D.pressed++;
        T.press++;
        return false;
    });
}

// ---- the router inside the app (mode=fake) --------------------------------------------------------------------------

function test_add_fake_start() {
    test_add("fake router: start", function() {
        test_ok(fake_router_start(), "HTTP server and UDP port 5351 open on this device");
        test_log("  fake router at " + fake_router_igd_url() + " and 127.0.0.1:" + string(FAKE_PMP_PORT));
        return false;
    });
}

/// After the demo's Close all: nothing is left on the router, and nothing but this device talked to it.
function test_add_fake_end() {
    test_add("fake router: end", function() {
        var F = global.fake;
        test_same(array_length(F.maps), 0, "no mapping left on the router");
        test_same(upnp_get_mapping_count(), 0, "GMUPnP keeps none");
        test_ok(F.http_requests >= 20, "HTTP requests answered: " + string(F.http_requests));
        test_ok(F.udp_packets >= 10, "PCP / NAT-PMP packets answered: " + string(F.udp_packets));
        test_same(F.other_ip, "", "only this device (127.0.0.1) talked to it");
        test_log("  fake router answered " + string(F.http_requests) + " HTTP requests and " + string(F.udp_packets) + " UDP packets");
        fake_router_stop();
        return false;
    });
}
