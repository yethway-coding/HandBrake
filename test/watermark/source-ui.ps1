# Exercise the installed WPF app through UI Automation on the Windows runner.
param([System.Diagnostics.Process]$App)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
function Find-KiwiControl([string]$Id, [string]$Name = "") {
    $idMatch = [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty, $Id)
    if ($Name) {
        $nameMatch = [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::NameProperty, $Name)
        $idMatch = [System.Windows.Automation.AndCondition]::new($idMatch, $nameMatch)
    }
    $processMatch = [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::ProcessIdProperty, $App.Id)
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    for ($i = 0; $i -lt 60; $i++) {
        if ($App.HasExited) { throw "Kiwi Encoder exited during UI test" }
        foreach ($window in $root.FindAll([System.Windows.Automation.TreeScope]::Children, $processMatch)) {
            $element = $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $idMatch)
            if ($element -and $element.Current.IsEnabled) { return $element }
        }
        Start-Sleep -Milliseconds 500
    }
    throw "Control unavailable: $Id"
}
$tab = Find-KiwiControl videoTab
$tab.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
$button = Find-KiwiControl ExtractSourcePreset
$button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
$format = Find-KiwiControl UseFormat
if ($format.Current.Name -notmatch 'MKV' -or
    $format.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState -ne 'On') {
    throw "Expected MKV match to be selected"
}
$info = (Find-KiwiControl SourceInfo).Current.Name
Write-Host $info
if ($info -notmatch 'CRF 23') { throw "Missing source CRF" }
$apply = Find-KiwiControl ApplyButton
$apply.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
Start-Sleep -Seconds 2
$dest = (Find-KiwiControl Destination).GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value
Write-Host "Source preset destination: $dest"
if ($dest -notmatch '\.mkv$') { throw "Expected MKV destination" }

# Export the applied job, not the previously selected built-in preset.
$button = Find-KiwiControl ExtractSourcePreset
$button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
$actions = Find-KiwiControl Actions
$actions.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Expand()
Start-Sleep -Milliseconds 500
$item = $actions.FindFirst([System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::NameProperty, 'Apply and export JSON…'))
$item.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
$actions.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Collapse()
(Find-KiwiControl ApplyButton).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
$path = Join-Path $env:RUNNER_TEMP 'KiwiSource.json'
$file = Find-KiwiControl '1001' 'File name:'
Start-Sleep -Seconds 2
$field = $file.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
Write-Host "Initial name: $($field.Current.Value) $($file.Current.Name)"
$field.SetValue($path)
Start-Sleep -Milliseconds 750
Write-Host "Requested name: $($field.Current.Value)"
$save = Find-KiwiControl '1' 'Save'
Write-Host "Save button: $($save.Current.Name)"
$save.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
for ($i=0; $i -lt 20 -and !(Test-Path $path); $i++) { Start-Sleep -Milliseconds 500 }
Start-Sleep -Milliseconds 500
if (!(Test-Path $path)) {
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $pm = [System.Windows.Automation.PropertyCondition]::new([System.Windows.Automation.AutomationElement]::ProcessIdProperty, $App.Id)
    foreach ($window in $root.FindAll([System.Windows.Automation.TreeScope]::Children, $pm)) {
        Write-Host "Window: $($window.Current.Name)"
        foreach ($el in $window.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)) {
            if ($el.Current.Name) { Write-Host "$($el.Current.AutomationId) $($el.Current.Name)" }
        }
    }
    Get-ChildItem "$env:RUNNER_TEMP/KiwiSmoke","$env:USERPROFILE/Documents","$env:RUNNER_TEMP","$env:GITHUB_WORKSPACE" -Filter '*.json' -File | ForEach-Object { Write-Host $_.FullName }
    throw "Preset was not saved"
}

$preset = (Get-Content $path -Raw | ConvertFrom-Json -Depth 80).PresetList[0]
Write-Host "Export: $($preset.FileFormat) $($preset.VideoEncoder) $($preset.VideoQualitySlider) $($preset.VideoPreset)"
if ($preset.FileFormat -ne 'av_mkv' -or $preset.VideoEncoder -ne 'x265_10bit' -or
    $preset.VideoQualitySlider -ne 23 -or $preset.VideoPreset -ne 'ultrafast') { throw 'Incorrect source preset' }
& .\HandBrakeCLI.exe --preset-import-file $path -Z $preset.PresetName -i "$env:GITHUB_WORKSPACE/source.mkv" -o source-test.mkv --stop-at duration:2
if ($LASTEXITCODE -or !(Test-Path source-test.mkv)) { throw 'Could not reimport source preset' }
Copy-Item source-test.mkv "$env:GITHUB_WORKSPACE/source-test.mkv"
