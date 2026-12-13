# Exercise the installed WPF app through UI Automation on the Windows runner.
param([System.Diagnostics.Process]$App)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
function Find-KiwiControl([string]$Id) {
    $idMatch = [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty, $Id)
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
