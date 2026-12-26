package ${YYAndroidPackageName};
import static com.gamemaker.ExtensionCore.ExtBridge.GMUPnPBridge.*;
import java.lang.String;
import java.nio.ByteBuffer;

public class GMUPnPInternal extends RunnerSocial {
    public double __EXT_NATIVE__GMUPnP_invocation_handler(ByteBuffer __ret_buffer, double __ret_buffer_length)
    {
        return __EXT_JNI__GMUPnP_invocation_handler(__ret_buffer, __ret_buffer_length);
    }
    public String __EXT_NATIVE__upnp_get_version()
    {
        return __EXT_JNI__upnp_get_version();
    }
    public String __EXT_NATIVE__upnp_last_error()
    {
        return __EXT_JNI__upnp_last_error();
    }
    public double __EXT_NATIVE__upnp_is_supported()
    {
        return __EXT_JNI__upnp_is_supported();
    }
    public double __EXT_NATIVE__upnp_set_options(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_set_options(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_set_listener(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_set_listener(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_clear_listener()
    {
        return __EXT_JNI__upnp_clear_listener();
    }
    public double __EXT_NATIVE__upnp_shutdown()
    {
        return __EXT_JNI__upnp_shutdown();
    }
    public double __EXT_NATIVE__upnp_discover(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_discover(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_get_external_ip(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_get_external_ip(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_add_port(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_add_port(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_remove_port(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_remove_port(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_list_ports(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_list_ports(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_remove_all(ByteBuffer __arg_buffer, double __arg_buffer_length)
    {
        return __EXT_JNI__upnp_remove_all(__arg_buffer, __arg_buffer_length);
    }
    public double __EXT_NATIVE__upnp_get_state()
    {
        return __EXT_JNI__upnp_get_state();
    }
    public double __EXT_NATIVE__upnp_get_router_type()
    {
        return __EXT_JNI__upnp_get_router_type();
    }
    public String __EXT_NATIVE__upnp_get_external_ip_cached()
    {
        return __EXT_JNI__upnp_get_external_ip_cached();
    }
    public String __EXT_NATIVE__upnp_get_local_address()
    {
        return __EXT_JNI__upnp_get_local_address();
    }
    public String __EXT_NATIVE__upnp_get_router_address()
    {
        return __EXT_JNI__upnp_get_router_address();
    }
    public double __EXT_NATIVE__upnp_get_mapping_count()
    {
        return __EXT_JNI__upnp_get_mapping_count();
    }
    public double __EXT_NATIVE__upnp_get_pending_count()
    {
        return __EXT_JNI__upnp_get_pending_count();
    }
}