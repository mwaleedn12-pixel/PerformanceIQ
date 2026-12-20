# Run from PowerShell with one authorized USB phone connected.
$ErrorActionPreference = 'Stop'
$apk = Join-Path $PSScriptRoot '..\build\app\outputs\flutter-apk\app-release.apk'
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$adb = Join-Path $sdk 'platform-tools\adb.exe'
if (!(Test-Path -LiteralPath $apk)) { throw 'Run flutter build apk --release first.' }
& $adb devices -l
$serial = & $adb -d get-serialno
if ($LASTEXITCODE -ne 0 -or !$serial -or $serial -eq 'unknown') {
    throw 'Connect one Android phone by USB and allow USB debugging.'
}
$package = 'com.performanceiq.performance_iq'
& $adb -s $serial install -r $apk
if ($LASTEXITCODE -ne 0) { throw 'Install failed. Keep the existing app and check the Android error.' }
& $adb -s $serial shell pm path $package
if ($LASTEXITCODE -ne 0) { throw 'Package verification failed.' }
& $adb -s $serial shell am start -W -n "$package/.MainActivity"
if ($LASTEXITCODE -ne 0) { throw 'Check the phone launcher for PerformanceIQ.' }
