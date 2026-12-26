#!/bin/bash
# Copies what extgen generated on the Mac (and the Mac/iOS binaries) back into this repo.
# MAC_SSH: extra ssh options for the Mac (for example -o HostName=<its address> when its .local name fails).
# Run it after every extgen run, before the next sync_to_mac.sh / sync_to_windowspc.sh: those send this repo's
# GMUPnP.yy, which must be the one extgen patched.
set -e
cd "$(dirname "$0")/../../.."
E=GMUPnP/source/GMUPnP_gml/extensions/GMUPnP
ssh $MAC_SSH macmini "cd ~/Github && tar cf - GMUPnP/source/GMUPnP_gml/scripts/GMUPnP_API GMUPnP/source/GMUPnP_gml/scripts/ExtensionCore_api \
  $E/GMUPnP.yy $E/injections $E/AndroidSource/Java $E/source/code_gen $E/source/cmake $E/source/CMakeLists.txt \
  $E/source/CMakePresets.json $E/source/extgen.schema.json \
  \$(ls -d $E/libGMUPnP.dylib $E/iOSSourceFromMac 2>/dev/null)" | tar xf -
