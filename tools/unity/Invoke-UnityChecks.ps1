# Runs the checks of the Unity project one after another and says what each came to: its own result line, its exit
# code and its time. A check that nobody runs goes stale unseen (docs/LESSONS.md H10), so all of them pass on the code
# of a store package before that package is built (docs/PLAY_RELEASE.md 10).
#
# usage (from the repository root): .\tools\unity\Invoke-UnityChecks.ps1 [-Only OfferCheck,BoosterCheck]
# Run node tools/unity/sync-engine.js first, so the project holds today's engine, levels and words. The logs go to
# out/unity/checks. The machine has memory for one Unity Editor, so this waits while another project uses one.
param([string[]]$Only = @())

$ErrorActionPreference = 'Stop'
$repository = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$project = Join-Path $repository 'unity'
$version = (Get-Content (Join-Path $project 'ProjectSettings\ProjectVersion.txt') -TotalCount 1) -replace '^m_EditorVersion:\s*', ''
$unity = "C:\Program Files\Unity\Hub\Editor\$version\Editor\Unity.exe"
$logs = Join-Path $repository 'out\unity\checks'

# Says: what the check writes to its log when it has passed; an exit code of 0 alone is also what a check that never
# ran leaves. PlaysOn: it plays in real time and closes the Editor itself; with -quit it would check nothing.
$checks = @(
    @{ Name = 'ProjectSetup';          Says = 'Project setup: the render pipeline' }
    @{ Name = 'EngineSmokeTest';       Says = 'Engine smoke test passed' }
    @{ Name = 'EconomyCheck';          Says = 'Economy check passed' }
    @{ Name = 'ProgressFileCheck';     Says = 'Progress file check passed' }
    @{ Name = 'AttemptLogCheck';       Says = 'Attempt log check passed' }
    @{ Name = 'BoosterCheck';          Says = 'Booster check passed' }
    @{ Name = 'OfferCheck';            Says = 'Offer check passed' }
    @{ Name = 'CloudCheck';            Says = 'Cloud check: passed' }
    @{ Name = 'ConsentCheck';          Says = 'Consent check: passed' }
    @{ Name = 'AvatarCheck';           Says = 'Avatar check: passed' }
    @{ Name = 'FinaleCheck';           Says = 'Finale check passed' }
    @{ Name = 'TouchWhileMovingCheck'; Says = 'Touch check passed' }
    @{ Name = 'RotationCheck';         Says = 'Rotation check passed' }
    @{ Name = 'CollectionMemoryCheck'; Says = 'Collection memory check: passed' }
    @{ Name = 'PaintingFormatCheck';   Says = 'Painting format: '; With = @('-buildTarget', 'Android') }
    @{ Name = 'AndroidToolchainCheck'; Says = 'Android toolchain: build target supported = True' }
    @{ Name = 'PurchaseCheck';         Says = 'Purchase check: PASSED'; PlaysOn = $true }
    @{ Name = 'PlayModeCheck';         Says = 'Play mode check: frame .* game errors: False'; PlaysOn = $true }
    @{ Name = 'MusicCheck';            Says = 'Music check: passed'; PlaysOn = $true }
)

# A test series of another project opens its next Editor seconds after it closes the last one, so after a wait the
# machine counts as free only when a minute has passed and no Editor is open.
function Wait-ForOtherEditors {
    while ($editors = @(Get-Process -Name Unity -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '*\Editor\Unity.exe' })) {
        Write-Output ('{0:HH:mm:ss} waiting for another Unity Editor to close (process {1})' -f (Get-Date), ($editors.Id -join ', '))
        $editors | Wait-Process
        Start-Sleep -Seconds 60
    }
}

function Get-FirstComplaints([string]$Log) {
    Select-String -Path $Log -Pattern 'error CS\d+', 'failed', 'Exception:' |
        Where-Object { $_.Line -notlike '*Licensing::*' } | Select-Object -First 8 | ForEach-Object { "    ! $($_.Line)" }
}

# A check this list does not name would never be run by it: better to stop here than to let it go stale.
$unlisted = @(Get-ChildItem (Join-Path $project 'Assets\Editor') -Filter '*Check.cs' | Where-Object { $checks.Name -notcontains $_.BaseName })
if ($unlisted) { throw "these checks are not in this script's list: $($unlisted.BaseName -join ', ')" }

$wanted = @($Only -split ',' | Where-Object { $_ })
$unknown = @($wanted | Where-Object { $checks.Name -notcontains $_ })
if ($unknown) { throw "no such check: $($unknown -join ', ')" }

New-Item -ItemType Directory -Force $logs | Out-Null
$failed = @()
$run = @($checks | Where-Object { -not $wanted -or $wanted -contains $_.Name })
foreach ($check in $run) {
    Wait-ForOtherEditors
    $log = Join-Path $logs "$($check.Name).log"
    $arguments = @('-batchmode', '-projectPath', "`"$project`"", '-executeMethod', "Puzzle.Client.EditorTools.$($check.Name).Run", '-logFile', "`"$log`"")
    if (-not $check.PlaysOn) { $arguments += '-quit' }
    if ($check.With) { $arguments += $check.With }

    $clock = [Diagnostics.Stopwatch]::StartNew()
    $editor = Start-Process -FilePath $unity -ArgumentList $arguments -PassThru
    $null = $editor.Handle # without it Windows PowerShell has no exit code once the process has ended
    $editor.WaitForExit()

    $said = Select-String -Path $log -Pattern $check.Says | Select-Object -Last 1
    $hasPassed = $editor.ExitCode -eq 0 -and $said
    Write-Output ('{0:HH:mm:ss} {1}: {2}, exit code {3}, {4:N0} s' -f (Get-Date), $check.Name, $(if ($hasPassed) { 'passed' } else { 'FAILED' }), $editor.ExitCode, $clock.Elapsed.TotalSeconds)
    if ($hasPassed) {
        Write-Output "    $($said.Line)"
        continue
    }

    $failed += $check.Name
    Get-FirstComplaints $log
    if ($check.Name -eq 'ProjectSetup') { throw 'the project does not set up, so no other check would mean anything' }
}

if ($failed) {
    Write-Output "$($failed.Count) of $($run.Count) checks FAILED: $($failed -join ', ')"
    exit 1
}

Write-Output "all $($run.Count) checks passed"
