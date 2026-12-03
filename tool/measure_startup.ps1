# Cold-start timing for Spindle on a USB-connected phone.
# Install a profile or release build first:
#   D:\dev\flutter\bin\flutter.bat run --profile
# Then (in another terminal):  .\tool\measure_startup.ps1 -Runs 5
param([int]$Runs = 5)

$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
$pkg = 'io.github.waasilaasif.spindle'
$times = @()

& $adb logcat -c
for ($i = 1; $i -le $Runs; $i++) {
    & $adb shell am force-stop $pkg | Out-Null
    Start-Sleep -Seconds 2
    $out = & $adb shell am start -W -n "$pkg/.MainActivity"
    $line = $out | Select-String 'TotalTime'
    if ($line) {
        $ms = [int]($line.ToString().Split(':')[1].Trim())
        $times += $ms
        Write-Output "Run ${i}: $ms ms"
    }
    Start-Sleep -Seconds 4
}

if ($times.Count -gt 0) {
    $sorted = $times | Sort-Object
    $median = $sorted[[int][math]::Floor($sorted.Count / 2)]
    Write-Output "Cold start (Android TotalTime) median: $median ms"
}

Write-Output "`nSpindle's own markers (last run):"
& $adb logcat -d | Select-String '\[perf\]' | Select-Object -Last 6
