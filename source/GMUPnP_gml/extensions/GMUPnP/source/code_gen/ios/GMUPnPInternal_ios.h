// ##### extgen :: Auto-generated file do not edit!! #####

#import <Foundation/Foundation.h>

@interface GMUPnPInternal : NSObject
- (char*)__EXT_NATIVE__upnp_get_version;
- (char*)__EXT_NATIVE__upnp_last_error;
- (double)__EXT_NATIVE__upnp_is_supported;
- (double)__EXT_NATIVE__upnp_set_options:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_set_listener:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_clear_listener;
- (double)__EXT_NATIVE__upnp_shutdown;
- (double)__EXT_NATIVE__upnp_discover:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_get_external_ip:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_add_port:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_remove_port:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_list_ports:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_remove_all:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (double)__EXT_NATIVE__upnp_get_state;
- (double)__EXT_NATIVE__upnp_get_router_type;
- (char*)__EXT_NATIVE__upnp_get_external_ip_cached;
- (char*)__EXT_NATIVE__upnp_get_local_address;
- (char*)__EXT_NATIVE__upnp_get_router_address;
- (double)__EXT_NATIVE__upnp_get_mapping_count;
- (double)__EXT_NATIVE__upnp_get_pending_count;
- (double)__EXT_NATIVE__GMUPnP_invocation_handler:(char*)__ret_buffer arg1:(double)__ret_buffer_length;
@end

