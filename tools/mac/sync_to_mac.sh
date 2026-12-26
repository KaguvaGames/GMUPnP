#!/bin/bash
# Copies the repo's sources (no build outputs) from this laptop to the Mac mini (~/Github/GMUPnP).
# MAC_SSH: extra ssh options for the Mac (for example -o HostName=<its address> when its .local name fails).
set -e
cd "$(dirname "$0")/../../.."
tar cf - --exclude=out --exclude='_work*' --exclude='*.dll' --exclude='*.dylib' --exclude='*.so' --exclude='*.zip' \
  --exclude='*.xcframework' --exclude=code_gen --exclude='CMakePresets.json' --exclude=cmake --exclude=.git GMUPnP \
  | ssh $MAC_SSH macmini 'mkdir -p ~/Github && cd ~/Github && tar xf -'
