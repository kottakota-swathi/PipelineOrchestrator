$global:CheckpointRoot = Join-Path $env:TEMP "PSOrchestratorCheckpoints"
function Save-Checkpoint {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$StageName, [hashtable]$Context, [string[]]$FilePaths = @())
    $dir = Join-Path $global:CheckpointRoot $StageName
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $Context | Export-Clixml -Path (Join-Path $dir "context.xml")
    foreach ($file in $FilePaths) { if (Test-Path $file) { Copy-Item $file -Destination $dir -Force } }
    Write-PipelineLog -Message "Checkpoint saved: $StageName"
}
function Restore-Checkpoint {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$StageName)
    $dir = Join-Path $global:CheckpointRoot $StageName
    if (-not (Test-Path $dir)) { Write-PipelineLog -Level 'WARN' -Message "No checkpoint for: $StageName"; return }
    $ctx = Import-Clixml -Path (Join-Path $dir "context.xml")
    Get-ChildItem $dir -Exclude "context.xml" | ForEach-Object { Copy-Item $_.FullName -Destination . -Force }
    Write-PipelineLog -Message "Checkpoint restored: $StageName"
    return $ctx
}
function Test-RollbackSafe {
    [CmdletBinding()]
    param([Parameter(Mandatory)][object]$Stage)
    if (-not $Stage.rollback) { return }
    foreach ($step in $Stage.rollback) {
        $errors = $null
        [System.Management.Automation.Language.Parser]::ParseInput($step.script, [ref]$null, [ref]$errors)
        if ($errors.Count -gt 0) { throw "Syntax error in rollback '$($step.name)'" }
    }
}
function Invoke-RollbackPlan {
    [CmdletBinding()]
    param([object]$Stage, [hashtable]$Context)
    if (-not $Stage) { return }
    Write-PipelineLog -Level 'WARN' -Message "Rolling back: $($Stage.name)"
    Restore-Checkpoint -StageName $Stage.name
    if ($Stage.rollback) {
        foreach ($step in $Stage.rollback) {
            try { Invoke-Expression $step.script; Write-PipelineLog -Message "  Rollback step done: $($step.name)" }
            catch { Write-PipelineLog -Level 'ERROR' -Message "  Rollback step failed: $($step.name)" }
        }
    }
}
function Get-RollbackHistory {
    [CmdletBinding()]
    param()
    if (-not (Test-Path $global:CheckpointRoot)) { Write-PipelineLog -Message "No rollback history"; return }
    Get-ChildItem $global:CheckpointRoot | Select-Object Name, CreationTime
}
function Remove-Checkpoints {
    [CmdletBinding()]
    param()
    if (Test-Path $global:CheckpointRoot) { Remove-Item $global:CheckpointRoot -Recurse -Force }
    Write-PipelineLog -Message "Checkpoints cleaned up"
}
