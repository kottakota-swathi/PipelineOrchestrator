function New-BearerToken {
    [CmdletBinding()]
    param([ValidateSet('GitHub','AzureDevOps')][string]$Provider)
    switch ($Provider) {
        'GitHub' { return "Bearer $env:GITHUB_TOKEN" }
        'AzureDevOps' { $b64 = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$env:ADO_TOKEN")); return "Basic $b64" }
    }
}
function Test-APIConnectivity {
    [CmdletBinding()]
    param([string]$Provider = 'GitHub')
    $url = if ($Provider -eq 'GitHub') { 'https://api.github.com' } else { 'https://dev.azure.com' }
    try { Invoke-RestMethod -Uri $url -Method Get -TimeoutSec 5 | Out-Null; Write-PipelineLog -Message "API OK: $url"; return $true }
    catch { Write-PipelineLog -Level 'WARN' -Message "Cannot reach $url"; return $false }
}
function Invoke-GitHubAPI {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Owner, [Parameter(Mandatory)][string]$Repo, [Parameter(Mandatory)][string]$SHA, [ValidateSet('pending','success','failure','error')][string]$State, [string]$Desc = 'Pipeline status')
    $url = "https://api.github.com/repos/$Owner/$Repo/statuses/$SHA"
    $body = @{ state=$State; description=$Desc; context='ci/ps-orchestrator' } | ConvertTo-Json
    try { Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType 'application/json' -Headers @{ Authorization=(New-BearerToken 'GitHub'); 'User-Agent'='PSOrchestrator' }; Write-PipelineLog -Message "GitHub status posted: $State" }
    catch { Write-PipelineLog -Level 'WARN' -Message "GitHub API failed: $($_.Exception.Message)" }
}
function Send-TeamsAlert {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Title, [Parameter(Mandatory)][string]$Body, [string]$Color = '#0076D7')
    if (-not $env:TEAMS_WEBHOOK) { Write-PipelineLog -Level 'WARN' -Message "TEAMS_WEBHOOK not set"; return }
    $payload = @{ '@type'='MessageCard'; themeColor=$Color; summary=$Title; sections=@(@{ activityTitle=$Title; activityText=$Body }) } | ConvertTo-Json -Depth 5
    try { Invoke-RestMethod -Uri $env:TEAMS_WEBHOOK -Method Post -Body $payload -ContentType 'application/json'; Write-PipelineLog -Message "Teams alert sent" }
    catch { Write-PipelineLog -Level 'WARN' -Message "Teams failed: $($_.Exception.Message)" }
}
function Send-PipelineStatus {
    [CmdletBinding()]
    param([hashtable]$Context, [string]$Status)
    $color = if ($Status -eq 'success') { '#2ecc71' } else { '#e74c3c' }
    $emoji = if ($Status -eq 'success') { 'SUCCESS' } else { 'FAILED' }
    Send-TeamsAlert -Title "Pipeline $emoji" -Body "Stage: $($Context.CurrentStage) | $Status" -Color $color
    Write-PipelineLog -Message "Notifications sent for: $Status"
}
