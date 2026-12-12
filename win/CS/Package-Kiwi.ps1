# Build architecture-specific WPF/worker executables and package the matching engine.
param(
    [Parameter(Mandatory)][ValidateSet("x64","arm64")][string]$Rid,
    [Parameter(Mandatory)][string]$Engine,
    [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference = "Stop"
$arch = if ($Rid -eq "x64") { "x86_64" } else { "arm64" }
$machine = if ($Rid -eq "x64") { 0x8664 } else { 0xaa64 }
$root = Resolve-Path "$PSScriptRoot/../.."
$out = [IO.Path]::GetFullPath($Output)
New-Item -Force -Type Directory $out | Out-Null
foreach ($project in "HandBrakeWPF", "HandBrake.Worker") {
    $target = if ($project -eq "HandBrakeWPF") { $out } else { "$out/worker" }
    dotnet publish "$PSScriptRoot/$project" -c Release -r "win-$Rid" -o $target `
        -p:AppendRuntimeIdentifierToOutputPath=true "-p:PublishProfile=publish_$Rid" `
        -p:PublishSingleFile=true -p:PublishReadyToRun=false -p:SelfContained=false `
        -p:EnableWindowsTargeting=true -p:ValidateExecutableReferencesMatchSelfContained=false
    if ($LASTEXITCODE) { throw "Publish failed for $project" }
}
Copy-Item "$out/worker/HandBrake.Worker.exe" $out -Force
Copy-Item $Engine "$out/hb.dll" -Force
foreach ($name in "hb.dll","KiwiEncoder.exe","HandBrake.Worker.exe") {
    $bytes = [IO.File]::ReadAllBytes("$out/$name")
    $offset = [BitConverter]::ToInt32($bytes, 60)
    if ([BitConverter]::ToUInt32($bytes,$offset) -ne 0x4550 -or
        [BitConverter]::ToUInt16($bytes,$offset+4) -ne $machine) {
        throw "Unexpected executable architecture for $name"
    }
}
Copy-Item "$PSScriptRoot/HandBrake.Nsis.Installer/KiwiEncoder.nsi","$PSScriptRoot/HandBrakeWPF/KiwiEncoder.ico","$root/LICENSE","$root/COPYING","$root/AUTHORS.markdown" $out -Force
$sha = git -C $root rev-parse HEAD
"https://github.com/yethway-coding/HandBrake/tree/$sha" | Set-Content "$out/Source.txt"
makensis "/DARCH=$arch" "$out/KiwiEncoder.nsi"
if ($LASTEXITCODE) { throw "Installer packaging failed" }
