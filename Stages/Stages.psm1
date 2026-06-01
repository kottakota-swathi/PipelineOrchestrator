function Test-Condition {
    [CmdletBinding()]
    param([string]$Expression, [hashtable]$Context)
    if ([string]::IsNullOrWhiteSpace($Expression)) { return $true }
    try { return [bool](Invoke-Expression $Expression) }
    catch { return $false }
}
function Invoke-Step {
    [CmdletBinding()]
    param([Parameter(Mandatory)][object]$Step, [hashtable]$Context)
    $maxRetry = if ($Step.retry) { $Step.retry } else { 1 }
    $timeout = if ($Step.timeout) { $Step.timeout } else { 300 }
    $attempt = 0
    $success = $false
    while ($attempt -lt $maxRetry -and -not $success) {
        $attempt++
        Write-PipelineLog -Message "  Running step: '$($Step.name)' attempt $attempt of $maxRetry"
        try {
            $job = Start-Job -ScriptBlock ([scriptblock]::Create($Step.script))
            $done = Wait-Job -Job $job -Timeout $timeout
            if (-not $done) { Stop-Job $job; Remove-Job $job; throw "Step timed out" }
            if ($job.State -eq 'Failed') { Receive-Job $job -ErrorAction Stop }
            Receive-Job $job | Write-Host
            Remove-Job $job
            $success = $true
            Write-PipelineLog -Message "  Step '$($Step.name)' completed"
        }
        catch {
            Write-PipelineLog -Level 'WARN' -Message "  Step failed: $($_.Exception.Message)"
            if ($attempt -ge $maxRetry) { throw }
            Start-Sleep -Seconds 3
        }
    }
}
function Invoke-Stage {
    [CmdletBinding()]
    param([Parameter(Mandatory)][object]$Stage, [hashtable]$Context)
    Format-StageBanner -StageName $Stage.name
    if (-not (Test-Condition -Expression $Stage.condition -Context $Context)) {
        Write-PipelineLog -Level 'WARN' -Message "Stage '$($Stage.name)' skipped"
        return
    }
    if ($Stage.parallel -eq $true) {
        $jobs = Invoke-Parallel -Steps $Stage.steps -Context $Context
        Wait-AllJobs -Jobs $jobs
    } else {
        foreach ($step in $Stage.steps) { Invoke-Step -Step $step -Context $Context }
    }
    Write-PipelineLog -Message "Stage '$($Stage.name)' finished"
}
