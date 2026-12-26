cmake_minimum_required(VERSION 3.18)

# =============================================================================
# third_party: talking to home routers (VERSION.txt names every download and its checksum).
#
#  - miniupnpc 2.3.5 (BSD-3-Clause): SSDP search and the UPnP IGD commands (AddPortMapping, ...).
#  - libnatpmp 20230423 (BSD-3-Clause): NAT-PMP. Its getgateway.c is left out: GMUPnP finds the default gateway itself
#    (src/native/upnp_gateway.cpp, which also covers Android and iOS) and passes it to initnatpmp().
#  - The files are unmodified; our settings are compile definitions here and config/miniupnpcstrings.h.
#  - Each library is an OBJECT library whose objects go straight into our library (EXT_MAIN_TARGET): on iOS a static
#    library never takes in the static libraries it links, so this is the only way they end in the xcframework.
# =============================================================================

enable_language(C)
add_library(ext_third_party INTERFACE)

set(UP_TP "${CMAKE_CURRENT_LIST_DIR}")
if(NOT EXT_MAIN_TARGET)
  message(FATAL_ERROR "[third_party] EXT_MAIN_TARGET is not set (include this folder from the generated CMakeLists.txt)")
endif()
foreach(_f miniupnpc/src/miniupnpc.c miniupnpc/include/miniupnpc.h libnatpmp/natpmp.c config/miniupnpcstrings.h)
  if(NOT EXISTS "${UP_TP}/${_f}")
    message(FATAL_ERROR "[third_party] missing ${UP_TP}/${_f}: the vendored sources are incomplete (see VERSION.txt)")
  endif()
endforeach()

# No build machine's folders in the built files (__FILE__, debug info)
get_filename_component(UP_SRC_ROOT "${UP_TP}" DIRECTORY)
function(up_no_paths lib)
  if(MSVC)
    # no separator at the end: a "\" before the closing quote would swallow the quote
    file(TO_NATIVE_PATH "${UP_SRC_ROOT}" _s)
    file(TO_NATIVE_PATH "${CMAKE_BINARY_DIR}" _b)
    target_compile_options(${lib} PRIVATE "/d1trimfile:${_s}" "/d1trimfile:${_b}")
  else()
    target_compile_options(${lib} PRIVATE "-ffile-prefix-map=${UP_SRC_ROOT}=gmupnp" "-ffile-prefix-map=${CMAKE_BINARY_DIR}=build")
  endif()
endfunction()
up_no_paths(${EXT_MAIN_TARGET})
if(MSVC)
  target_link_options(${EXT_MAIN_TARGET} PRIVATE "/PDBALTPATH:%_PDB%")
endif()

set(_UP_DEFS MINIUPNP_STATICLIB NATPMP_STATICLIB ENABLE_STRNATPMPERR MINIUPNPC_SET_SOCKET_TIMEOUT MINIUPNPC_GET_SRC_ADDR)
if(WIN32)
  list(APPEND _UP_DEFS _CRT_SECURE_NO_WARNINGS _WINSOCK_DEPRECATED_NO_WARNINGS _WIN32_WINNT=0x0601)
elseif(APPLE)
  list(APPEND _UP_DEFS _DARWIN_C_SOURCE)
else()
  list(APPEND _UP_DEFS _DEFAULT_SOURCE _BSD_SOURCE _XOPEN_SOURCE=600)
endif()

# --- miniupnpc ---------------------------------------------------------------
set(_MINIUPNPC_SRC
  miniupnpc.c miniwget.c minixml.c igd_desc_parse.c minisoap.c minissdpc.c upnpcommands.c upnpreplyparse.c
  upnperrors.c connecthostport.c portlistingparse.c receivedata.c upnpdev.c addr_is_reserved.c)
list(TRANSFORM _MINIUPNPC_SRC PREPEND "${UP_TP}/miniupnpc/src/")
add_library(tp_miniupnpc OBJECT ${_MINIUPNPC_SRC})
target_include_directories(tp_miniupnpc PRIVATE "${UP_TP}/config" "${UP_TP}/miniupnpc/include" "${UP_TP}/miniupnpc/src")
target_compile_definitions(tp_miniupnpc PRIVATE ${_UP_DEFS})

# --- libnatpmp ---------------------------------------------------------------
set(_NATPMP_SRC "${UP_TP}/libnatpmp/natpmp.c")
if(WIN32)
  list(APPEND _NATPMP_SRC "${UP_TP}/libnatpmp/wingettimeofday.c")
endif()
add_library(tp_natpmp OBJECT ${_NATPMP_SRC})
target_include_directories(tp_natpmp PRIVATE "${UP_TP}/libnatpmp")
target_compile_definitions(tp_natpmp PRIVATE ${_UP_DEFS})
if(WIN32)
  target_compile_definitions(tp_natpmp PRIVATE WIN32_LEAN_AND_MEAN)  # miniupnpc defines it itself
endif()

foreach(lib tp_miniupnpc tp_natpmp)
  set_target_properties(${lib} PROPERTIES POSITION_INDEPENDENT_CODE ON C_STANDARD 99)
  up_no_paths(${lib})
  if(MSVC)
    target_compile_options(${lib} PRIVATE /W1 /utf-8)
  else()
    target_compile_options(${lib} PRIVATE -w)
  endif()
  if(ANDROID)
    target_compile_options(${lib} PRIVATE -fvisibility=hidden)
  endif()
  target_sources(${EXT_MAIN_TARGET} PRIVATE $<TARGET_OBJECTS:${lib}>)
endforeach()

# GMUPnP's own files include both libraries
target_include_directories(${EXT_MAIN_TARGET} PRIVATE "${UP_TP}/miniupnpc/include" "${UP_TP}/libnatpmp")
target_compile_definitions(${EXT_MAIN_TARGET} PRIVATE MINIUPNP_STATICLIB NATPMP_STATICLIB ENABLE_STRNATPMPERR)
if(WIN32)
  target_link_libraries(${EXT_MAIN_TARGET} PRIVATE ws2_32 iphlpapi)
endif()
