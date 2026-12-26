package com.gamemaker.ExtensionCore.ExtBridge;
import java.lang.String;
import java.nio.ByteBuffer;
import ${YYAndroidPackageName}.GMExtUtils;

public final class GMUPnPBridge {
    static {
        // this is the extension lib name
        System.loadLibrary("GMUPnP");
        nativeRegister();
    }
    // this registers the native functions on the C++ layer
    private static native void nativeRegister();

    public static String __EXT_JAVA__GetExtensionOption(String extName, String optName)
    {
        return GMExtUtils.GetExtensionOption(extName, optName);
    }

    public static native double __EXT_JNI__GMUPnP_invocation_handler(ByteBuffer __ret_buffer, double __ret_buffer_length);
    public static native String __EXT_JNI__upnp_get_version();
    public static native String __EXT_JNI__upnp_last_error();
    public static native double __EXT_JNI__upnp_is_supported();
    public static native double __EXT_JNI__upnp_set_options(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_set_listener(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_clear_listener();
    public static native double __EXT_JNI__upnp_shutdown();
    public static native double __EXT_JNI__upnp_discover(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_get_external_ip(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_add_port(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_remove_port(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_list_ports(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_remove_all(ByteBuffer __arg_buffer, double __arg_buffer_length);
    public static native double __EXT_JNI__upnp_get_state();
    public static native double __EXT_JNI__upnp_get_router_type();
    public static native String __EXT_JNI__upnp_get_external_ip_cached();
    public static native String __EXT_JNI__upnp_get_local_address();
    public static native String __EXT_JNI__upnp_get_router_address();
    public static native double __EXT_JNI__upnp_get_mapping_count();
    public static native double __EXT_JNI__upnp_get_pending_count();
}