// ##### extgen :: Auto-generated file do not edit!! #####

#import "GMUPnPInternal_ios.h"
#import "native/GMUPnPInternal_exports.h"
#import <objc/runtime.h>


extern "C" const char* extOptGetString(char* _ext, char* _opt);

// Adapter: matches const signature expected by the C++ API
static const char* ExtOptGetString(const char* ext, const char* opt)
{
    return extOptGetString(const_cast<char*>(ext), const_cast<char*>(opt));
}

static BOOL GMIsSubclassOf(Class cls, Class base)
{
    for (Class c = cls; c != Nil; c = class_getSuperclass(c)) {
        if (c == base) return YES;
    }
    return NO;
}

static void GMInjectSelectorsIntoSubclass(Class subclass, Class base)
{
    // Build set of methods already defined on subclass
    unsigned subCount = 0;
    Method *subList = class_copyMethodList(subclass, &subCount);

    CFMutableSetRef owned = CFSetCreateMutable(kCFAllocatorDefault, 0, NULL);
    for (unsigned i = 0; i < subCount; ++i) {
        CFSetAddValue(owned, method_getName(subList[i]));
    }

    // Walk base class methods
    unsigned baseCount = 0;
    Method *baseList = class_copyMethodList(base, &baseCount);

    for (unsigned i = 0; i < baseCount; ++i) {
        SEL sel = method_getName(baseList[i]);
        const char *name = sel_getName(sel);

        // Only inject extension selectors (methods prefixed with __EXT_NATIVE__)
        if (!name || strncmp(name, "__EXT_NATIVE__", 13) != 0) continue;

        // Add only if subclass doesn't already have it
        if (!CFSetContainsValue(owned, sel)) {
            IMP imp = method_getImplementation(baseList[i]);
            const char *types = method_getTypeEncoding(baseList[i]);
            if (class_addMethod(subclass, sel, imp, types)) {
                CFSetAddValue(owned, sel);
            }
        }
    }

    if (subList) free(subList);
    if (baseList) free(baseList);
    if (owned) CFRelease(owned);
}

@implementation GMUPnPInternal

+ (void)load
{
    // Find all loaded classes
    int num = objc_getClassList(NULL, 0);
    if (num <= 0) return;

    Class *classes = (Class *)malloc(sizeof(Class) * (unsigned)num);
    num = objc_getClassList(classes, num);

    Class base = [GMUPnPInternal class];

    for (int i = 0; i < num; ++i) {
        Class cls = classes[i];
        if (cls == base) continue;

        // We only care about direct or indirect subclasses
        if (GMIsSubclassOf(cls, base)) {
            GMInjectSelectorsIntoSubclass(cls, base);
        }
    }

    free(classes);

    gm::details::GMRTRunnerInterface ri{};
    ri.ExtOptGetString = &ExtOptGetString;
    GMExtensionInitialise(&ri, sizeof(ri));
}

- (char*)__EXT_NATIVE__upnp_get_version
{
    return __EXT_NATIVE__upnp_get_version();
}
- (char*)__EXT_NATIVE__upnp_last_error
{
    return __EXT_NATIVE__upnp_last_error();
}
- (double)__EXT_NATIVE__upnp_is_supported
{
    return __EXT_NATIVE__upnp_is_supported();
}
- (double)__EXT_NATIVE__upnp_set_options:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_set_options(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_set_listener:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_set_listener(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_clear_listener
{
    return __EXT_NATIVE__upnp_clear_listener();
}
- (double)__EXT_NATIVE__upnp_shutdown
{
    return __EXT_NATIVE__upnp_shutdown();
}
- (double)__EXT_NATIVE__upnp_discover:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_discover(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_get_external_ip:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_get_external_ip(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_add_port:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_add_port(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_remove_port:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_remove_port(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_list_ports:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_list_ports(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_remove_all:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__upnp_remove_all(__arg_buffer, __arg_buffer_length);
}
- (double)__EXT_NATIVE__upnp_get_state
{
    return __EXT_NATIVE__upnp_get_state();
}
- (double)__EXT_NATIVE__upnp_get_router_type
{
    return __EXT_NATIVE__upnp_get_router_type();
}
- (char*)__EXT_NATIVE__upnp_get_external_ip_cached
{
    return __EXT_NATIVE__upnp_get_external_ip_cached();
}
- (char*)__EXT_NATIVE__upnp_get_local_address
{
    return __EXT_NATIVE__upnp_get_local_address();
}
- (char*)__EXT_NATIVE__upnp_get_router_address
{
    return __EXT_NATIVE__upnp_get_router_address();
}
- (double)__EXT_NATIVE__upnp_get_mapping_count
{
    return __EXT_NATIVE__upnp_get_mapping_count();
}
- (double)__EXT_NATIVE__upnp_get_pending_count
{
    return __EXT_NATIVE__upnp_get_pending_count();
}
- (double)__EXT_NATIVE__GMUPnP_invocation_handler:(char*)__arg_buffer arg1:(double)__arg_buffer_length
{
    return __EXT_NATIVE__GMUPnP_invocation_handler(__arg_buffer, __arg_buffer_length);
}
@end

