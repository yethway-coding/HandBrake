# Exercise the installed worker API with an actual Kiwi Encoder GUI as owner.
param([Diagnostics.Process]$Owner, [string]$Source, [string]$Image)
$ErrorActionPreference = 'Stop'
$port = 18038
$token = [guid]::NewGuid().ToString()
$endpoint = "http://127.0.0.1:$port"
$headers = @{token=$token}
$worker = Start-Process .\HandBrake.Worker.exe -WorkingDirectory $PWD.Path -Environment @{
    HB_PID="$($Owner.Id)"; HB_PORT="$port"; HB_TOKEN=$token
} -PassThru -RedirectStandardOutput worker.log -RedirectStandardError worker.err
try {
    for ($i=0; $i -lt 50; $i++) {
        if ($worker.HasExited) { throw 'Worker failed to start' }
        try {
            Invoke-RestMethod "$endpoint/Version" -Headers $headers -TimeoutSec 3 | Out-Null
            break
        } catch { Start-Sleep -Milliseconds 200 }
    }
    $output = Join-Path $PWD 'worker.mp4'
    $command = @{
        InitialiseCommand=@{Mode=1; AllowDisconnectedWorker=$false; LogVerbosity=1
            LogDirectory=$PWD.Path; LogFile=(Join-Path $PWD 'activity.txt')}
        EncodeJob=@{
            Source=@{Path=$Source; Title=1; Angle=1; Range=@{Type='chapter'; Start=1; End=1}}
            Destination=@{File=$output; Mux='av_mp4'}
            Audio=@{AudioList=@(@{Track=0; Encoder="av_aac"; Bitrate=160; Mixdown=4; Samplerate=0}); CopyMask=@(); FallbackEncoder='av_aac'}
            Subtitle=@{SubtitleList=@(); Search=@{Enable=$false}}
            PAR=@{Num=1; Den=1}
            Filters=@{FilterList=@(@{ID=34; Settings=@{layers=@(@{
                path=$Image; enabled=$true; width=4000; height=2667; scale=2; position=2
                marginX=16; marginY=16; opacity=100; entire=$true; lock=$true
            })}})}
            Video=@{Encoder='x264'; Preset='medium'; Profile='main'; Level='3.1'; Quality=21}
        }
    }
    $reply = Invoke-RestMethod "$endpoint/StartEncode" -Headers $headers -Method Post -ContentType application/json -Body ($command | ConvertTo-Json -Depth 20)
    if (!$reply.WasSuccessful) { throw "StartEncode failed $reply" }
    # The former name-based watchdog stopped even healthy jobs at the first tick.
    Start-Sleep 12
    if ($worker.HasExited -or $Owner.HasExited) { throw 'Worker or GUI exited prematurely' }
    for ($i=0; $i -lt 180; $i++) {
        $state = Invoke-RestMethod "$endpoint/PollEncodeProgress" -Headers $headers
        if ($state.State -eq 'WORKDONE') { break }
        Start-Sleep 1
    }
    if ($state.State -ne 'WORKDONE' -or $state.WorkDone.Error -ne 0 -or !(Get-Item $output).Length) {
        throw "Worker encode failed $($state | ConvertTo-Json)"
    }
    Copy-Item $output "$env:GITHUB_WORKSPACE/worker.mp4"
    $null = $Owner.CloseMainWindow()
    if (!$Owner.WaitForExit(10000)) { throw 'GUI did not close' }
    if (!$worker.WaitForExit(10000) -or $worker.ExitCode -ne 0) { throw 'Worker failed to follow GUI exit' }
} finally {
    if (!$worker.HasExited) { $worker.Kill() }
    Get-Content worker.log, worker.err -Tail 25
}
