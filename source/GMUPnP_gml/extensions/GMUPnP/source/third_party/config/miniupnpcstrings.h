/* GMUPnP's miniupnpcstrings.h (miniupnpc makes it from miniupnpcstrings.h.in when it is built with its own scripts).
 * The strings go into the SSDP search and the SOAP requests' Server / User-Agent headers. */
#ifndef MINIUPNPCSTRINGS_H_INCLUDED
#define MINIUPNPCSTRINGS_H_INCLUDED

#if defined(_WIN32)
#define OS_STRING "Windows"
#elif defined(__ANDROID__)
#define OS_STRING "Android"
#elif defined(__APPLE__)
#include <TargetConditionals.h>
#if TARGET_OS_IPHONE
#define OS_STRING "iOS"
#else
#define OS_STRING "macOS"
#endif
#elif defined(__linux__)
#define OS_STRING "Linux"
#else
#define OS_STRING "Unknown"
#endif
#define MINIUPNPC_VERSION_STRING "2.3.5"

/* according to "UPnP Device Architecture 1.1" */
#define UPNP_VERSION_MAJOR 1
#define UPNP_VERSION_MINOR 1
#define UPNP_VERSION_STRING "UPnP/1.1"

#endif
