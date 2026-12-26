param([switch]$Autotest, [Parameter(Mandatory)][string]$Out, [string]$Android = "D:\Android", [string]$Switches = "autotest=1", [string]$Resume = "", [switch]$Debuggable)
# Builds the demo APK from a COPY of the project (never the repo folder).
#   powershell -ExecutionPolicy Bypass -File tools\windows\apk.ps1 -Out <folder> [-Autotest] [-Android <folder>]
# Output: <Out>\gmupnp-<demo or autotest>-debugkey-<yyyyMMdd-HHmm>-<commit>.apk, a release build signed with Android's
# debug key (install it with: adb install -r <apk>). -Autotest: it runs its self-test by itself; -Switches: the words of
# demo_switches.txt (commas for spaces), such as autotest,mode=tunnel,igd_url=http://10.0.2.2:15000/rootDesc.xml,...
# The -Android folder holds jdk17, sdk and gm_user, a copy of GameMaker's user folder (licence + local_settings.json
# with the jdk / sdk / ndk paths), so the IDE's own settings stay untouched. Runtime 2024.14.4.268.
# Igor's release build stops at Gradle without a keystore: the script then removes the empty release signing from the
# generated Gradle project, signs with the debug key and runs assembleRelease itself. -Resume <Out>\src_<stamp>: only that
# last part, on a copy whose Igor step already made the Gradle project (when a busy machine ran out of time).
# -Debuggable: marks the APK debuggable (run-as can read its files). Not for the self-test: with Android's JNI checks on,
# GameMaker 2024.14's runner aborts as soon as GML opens a UDP socket (network_create_socket_ext ->
# AcquireMulticastLock called with the wrong JNI return type), and the fake router of mode=fake needs one.
$ErrorActionPreference = "Continue"  # PowerShell 5 turns a native tool's stderr into errors: failures are checked below
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$project = "$repo\source\GMUPnP_gml"
$rt = "C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.4.268"
$igor = "$rt\bin\igor\windows\x64\Igor.exe"
$env:JAVA_HOME = "$Android\jdk17"; $env:ANDROID_HOME = "$Android\sdk"; $env:ANDROID_SDK_ROOT = "$Android\sdk"
$env:GRADLE_OPTS = "-Dorg.gradle.daemon=false"

$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$commit = (git -C $repo rev-parse --short HEAD 2>$null)
if (-not $commit) { $commit = "nocommit" } else { $commit = $commit.Trim() }
if (git -C $repo status --porcelain 2>$null) { $commit += "-dirty" }
$src = "$Out\src_$stamp"
if ($Resume) { $src = $Resume; $stamp = (Split-Path $Resume -Leaf).Substring(4) }
if (-not $Resume) {
New-Item -ItemType Directory -Force $src | Out-Null
robocopy $project $src /E /NFL /NDL /NJH /NJS /NP | Out-Null
# phones (arm64) and emulators (x86_64)
$opt = "$src\options\android\options_android.yy"
[IO.File]::WriteAllText($opt, [IO.File]::ReadAllText($opt).Replace('"option_android_arch_x86_64":false', '"option_android_arch_x86_64":true'))
$kind = 'demo'
if ($Autotest) {
    # the demo starts its test by itself when this file is inside (see demo_switch)
    $kind = 'autotest'
    New-Item -ItemType Directory -Force "$src\datafiles" | Out-Null
    [IO.File]::WriteAllText("$src\datafiles\demo_switches.txt", ($Switches -replace ",", " "))
    $yyp = "$src\GMUPnP.yyp"
    $inc = '{"$GMIncludedFile":"","%Name":"demo_switches.txt","CopyToMask":-1,"filePath":"datafiles","name":"demo_switches.txt","resourceType":"GMIncludedFile","resourceVersion":"2.0",},'
    [IO.File]::WriteAllText($yyp, [IO.File]::ReadAllText($yyp).Replace('"IncludedFiles":[', '"IncludedFiles":[' + "`n    " + $inc))
}
$pkg = "com.kaguva.gmupnp"

$log = "$Out\igor_$stamp.log"
Start-Process -WindowStyle Hidden "$env:ANDROID_HOME\platform-tools\adb.exe" "start-server"; Start-Sleep 3
Push-Location $src   # Igor writes output\<Project> under the folder it starts from: keep it in the copy
& $igor -j=2 "--project=$src\GMUPnP.yyp" "--user=$Android\gm_user" "--runtimePath=$rt" "--cache=$src\_cache" "--temp=$src\_temp" "--config=Default" "--tf=$src\GMUPnP.apk" -- Android Package *> $log
Pop-Location
}
else { $kind = $(if ($Autotest) { "autotest" } else { "demo" }); $pkg = "com.kaguva.gmupnp"; $log = "$Out\igor_$stamp.log" }
$proj = "$src\_cache\android\Default"
$gradle = "$proj\$pkg\build.gradle"
if (-not (Test-Path $gradle)) { throw "Igor made no Gradle project: see $log" }
$g = [IO.File]::ReadAllText($gradle)
$g = [regex]::Replace($g, "\n\t\t\t(signingConfig signingConfigs\.debug|debuggable true)(?=\r?\n)", "")  # an earlier run's changes
$g = [regex]::Replace($g, "(?s)\tsigningConfigs \{.*?\n    \}\r?\n", "", 1)
$g = $g.Replace("signingConfig signingConfigs.release", "")
$g = $g.Replace("getIsDefault().set(true)", "getIsDefault().set(true)`n`t`t`tsigningConfig signingConfigs.debug$(if ($Debuggable) { "`n`t`t`tdebuggable true" })")
[IO.File]::WriteAllText($gradle, $g)
Remove-Item "$proj\$pkg\build\outputs\apk\release\*.apk" -ErrorAction SilentlyContinue
& cmd /c "`"$proj\gradle\gradlew.bat`" --no-daemon -p `"$proj`" assembleRelease" *>> $log
$apk = Get-ChildItem "$proj\$pkg\build\outputs\apk\release\*.apk" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $apk) { throw "No APK: see $log" }
$final = "$Out\gmupnp-$kind-debugkey-$stamp-$commit.apk"
Copy-Item $apk $final
"APK: $final ($([math]::Round((Get-Item $final).Length/1MB, 1)) MB)"
"Log: $log"
