"""Puts into GMUPnP.yy what extgen's output lacks (run by tools/mac/extgen.sh; twice does no harm): the description, the
final function, the HTML5 file, the iOS framework and the Android permissions. Then makes GMUPnP.js (tools/web/make_web.py)."""
import json, pathlib, re, subprocess, sys
ROOT = pathlib.Path(__file__).resolve().parents[1]
F = ROOT / 'source/GMUPnP_gml/extensions/GMUPnP/GMUPnP.yy'
d = json.loads(re.sub(r',(\s*[}\]])', r'\1', F.read_text(encoding='utf-8')))


def framework(n):
    return {"$GMExtensionFrameworkEntry": "", "%Name": n, "embed": 0, "name": n, "resourceType": "GMExtensionFrameworkEntry", "resourceVersion": "2.0",
            "weakReference": False}


def proxy(name, mask):
    return {"$GMProxyFile": "", "%Name": name, "name": name, "resourceType": "GMProxyFile", "resourceVersion": "2.0", "TargetMask": mask}


d['description'] = 'Opens a port on the player\'s router so others can join a hosted game: UPnP IGD, PCP and NAT-PMP, external IP, leases with auto-renew, clean removal at game end'
d['extensionVersion'] = '1.0.0'
d['license'] = 'BSD-3-Clause'
# INTERNET is in every GameMaker Android game; the multicast permission lets the SSDP search reach the router on Wi-Fi
d['androidPermissions'] = ['android.permission.CHANGE_WIFI_MULTICAST_STATE', 'android.permission.ACCESS_NETWORK_STATE', 'android.permission.ACCESS_WIFI_STATE']
d['androidcodeinjection'] = ''
d['iosSystemFrameworkEntries'] = [framework('Foundation.framework')]
d['iosThirdPartyFrameworkEntries'] = [framework('GMUPnP.xcframework')]
d['options'] = []
d['ioscodeinjection'] = ''
# iOS 14+: a search of the local network needs this text (the system asks the player once)
d['iosplistinject'] = '<key>NSLocalNetworkUsageDescription</key>\n<string>Finds your router to open a port so other players can join your game.</string>'
d['maclinkerflags'] = '-ObjC'
for f in d['files']:
    f.pop('order', None)  # newer extgen writes it, GameMaker 2024.14 refuses the file
    f['final'] = 'upnp_shutdown'
    names = [p['name'] for p in f['ProxyFiles']]
    want = [('GMUPnP.js', 5), ('GMUPnP.dll', 6), ('libGMUPnP.dylib', 1), ('libGMUPnP.so', 7)]
    f['ProxyFiles'] = [proxy(n, m) for n, m in want]
F.write_text(json.dumps(d, indent=2, ensure_ascii=False) + '\n', encoding='utf-8', newline='\n')
web = ROOT / 'tools/web/make_web.py'
if web.exists():
    subprocess.check_call([sys.executable, str(web)])
print('GMUPnP.yy:', len(d['files'][0]['functions']), 'functions')
