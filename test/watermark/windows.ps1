# Windows runner smoke test. Use an isolated installation in a disposable VM.
param([string]$Installer, [string]$Cli, [string]$Source)
$ErrorActionPreference = "Stop"
$dir = Join-Path $env:RUNNER_TEMP "KiwiSmoke"
$setup = Start-Process $Installer -ArgumentList "/S", "/D=$dir" -Wait -PassThru
if ($setup.ExitCode -ne 0) { throw "Install failed ($($setup.ExitCode))" }
$exe = Join-Path $dir 'KiwiEncoder.exe'
$icon = Resolve-Path "win/CS/HandBrakeWPF/Views/Images/logo128.png"
$inputPath = (Resolve-Path $Source).Path
$cliPath = (Resolve-Path $Cli).Path
Push-Location $dir
try {
    Copy-Item $cliPath ".\HandBrakeCLI.exe"
    $cliPath = (Resolve-Path ".\HandBrakeCLI.exe").Path
    & $cliPath --preset-export Kiwi --preset-export-file base.json -e x264 --encoder-preset ultrafast --crop 0:0:0:0
    if ($LASTEXITCODE) { throw "Unable to export test preset" }
    $preset = Get-Content base.json -Raw | ConvertFrom-Json -Depth 80
    $layer = @{ path=$icon.Path; enabled=$true; width=80; height=80; scale=100; position=0; opacity=100; entire=$true; lock=$true }
    $json = ConvertTo-Json -InputObject @($layer) -Compress
    $preset.PresetList[0] | Add-Member -NotePropertyName PictureWatermarks -NotePropertyValue $json -Force
    $preset | ConvertTo-Json -Depth 80 | Set-Content -Encoding utf8 test.json
    & $cliPath --preset-import-file test.json -Z Kiwi --min-duration 0 -i $inputPath -o result.mp4 2>&1 | Tee-Object -FilePath encode.log
    if ($LASTEXITCODE -or !(Select-String 'watermark: 1 layer' encode.log)) { throw "Watermark encode failed" }
    Copy-Item result.mp4 "$env:GITHUB_WORKSPACE/result.mp4"
    if (![Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes("$dir/result.mp4")).Contains("Kiwi Encoder 0.1.6")) { throw "Missing writing application" }
    foreach ($ext in 'png','jpg') {
        $layer.path = "$env:GITHUB_WORKSPACE/bars.$ext"
        $preset.PresetList[0].PictureWatermarks = ConvertTo-Json -InputObject @($layer) -Compress
        $preset | ConvertTo-Json -Depth 80 | Set-Content -Encoding utf8 bars.json
        & $cliPath --preset-import-file bars.json -Z Kiwi --min-duration 0 -i $inputPath -o "$env:GITHUB_WORKSPACE/bars-$ext.mp4" --stop-at duration:1
        if ($LASTEXITCODE) { throw "Color test encode failed for $ext" }
    }
    $inputPath = "$env:GITHUB_WORKSPACE/source.mkv"
    $app = Start-Process $exe -WorkingDirectory $dir -ArgumentList ('"' + $inputPath + '"') -PassThru
    for ($i=0; $i -lt 40; $i++) {
        Start-Sleep 1
        $app.Refresh()
        if ($app.HasExited) { throw "Kiwi Encoder exited with $($app.ExitCode)" }
        if ($app.MainWindowTitle -match 'Kiwi Encoder|source.mkv') { break }
    }
    Write-Host "Main window $($app.MainWindowTitle)"
    if (!$app.MainWindowHandle -or !$app.Responding) { throw "GUI failed to launch" }
    if ($app.MainWindowTitle -notmatch 'Kiwi Encoder|source.mkv') { throw "Unexpected GUI title" }
    & "$PSScriptRoot/source-ui.ps1" -App $app
    & "$PSScriptRoot/worker.ps1" -Owner $app -Source "$env:GITHUB_WORKSPACE/motion.mp4" -Image "$env:GITHUB_WORKSPACE/logo.jpg"
}
finally {
    Pop-Location
}
