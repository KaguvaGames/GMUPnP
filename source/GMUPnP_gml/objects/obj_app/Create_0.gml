// The self-test, or the demo.
if (os_browser == browser_not_a_browser) exception_unhandled_handler(function(e) {
    // write it down and stop, instead of a window that waits for somebody
    var f = file_text_open_append("gmupnp_log.txt");
    file_text_write_string(f, "RESULT=FAIL " + e.longMessage);
    file_text_writeln(f);
    file_text_close(f);
    show_debug_message("[gmupnp] RESULT=FAIL " + e.longMessage);
    return 1;
});
testing = demo_switch("autotest");
if (testing) test_begin();
else demo_begin(demo_switch("shots"));
