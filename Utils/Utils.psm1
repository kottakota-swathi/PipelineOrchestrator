function Write-PipelineLog {
    param([string]$Level = 'INFO', [Parameter(Mandatory)][string]$Message)
    $color = if ($Level -eq 'ERROR') {'Red'} elseif ($Level -eq 'WARN') {'Yellow'} else {'Cyan'}
    $ts = (Get-Date).ToString('HH:mm:ss')
    Write-Host "[$ts][$Level] $Message" -ForegroundColor $color
    "[$ts][$Level] $Message" | Out-File -FilePath "pipeline.log" -Append
}
function Format-StageBanner {
    param([Parameter(Mandatory)][string]$StageName)
    Write-Host "`n$('=' * 50)" -ForegroundColor DarkCyan
    Write-Host "  STAGE: $($StageName.ToUpper())" -ForegroundColor Cyan
    Write-Host "$('=' * 50)`n" -ForegroundColor DarkCyan
}
