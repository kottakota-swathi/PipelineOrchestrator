function Invoke-Parallel {
    [CmdletBinding()]
    param([Parameter(Mandatory)][object[]]$Steps, [hashtable]$Context)
    $jobs = @()
    foreach ($step in $Steps) {
        Write-PipelineLog -Message "  Launching parallel step: '$($step.name)'"
        $job = Start-Job -Name $step.name -ScriptBlock ([scriptblock]::Create($step.script))
        $jobs += $job
    }
    Write-PipelineLog -Message "  $($jobs.Count) parallel jobs launched"
    return $jobs
}
function Wait-AllJobs {
    [CmdletBinding()]
    param([Parameter(Mandatory)][System.Management.Automation.Job[]]$Jobs, [int]$PollIntervalMs = 500)
    Write-PipelineLog -Message "  Waiting for $($Jobs.Count) jobs..."
    while ($Jobs | Where-Object { $_.State -eq 'Running' }) { Start-Sleep -Milliseconds $PollIntervalMs }
    $results = @{}
    $failed = @()
    foreach ($job in $Jobs) {
        if ($job.State -eq 'Failed') { $failed += $job.Name; Write-PipelineLog -Level 'ERROR' -Message "  Job '$($job.Name)' FAILED" }
        else { $results[$job.Name] = Receive-Job $job; Write-PipelineLog -Message "  Job '$($job.Name)' completed" }
        Remove-Job $job
    }
    if ($failed.Count -gt 0) { Stop-AllJobs; throw "Failed jobs: $($failed -join ', ')" }
    return $results
}
function Stop-AllJobs {
    [CmdletBinding()]
    param([System.Management.Automation.Job[]]$Jobs = (Get-Job))
    if ($Jobs.Count -eq 0) { return }
    $Jobs | Stop-Job -PassThru | Remove-Job
    Write-PipelineLog -Level 'WARN' -Message "  All jobs stopped"
}
function Get-JobResult {
    [CmdletBinding()]
    param([Parameter(Mandatory)][System.Management.Automation.Job]$Job)
    return Receive-Job -Job $Job -Keep
}
