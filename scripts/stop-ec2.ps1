<#
.SYNOPSIS
  Stops the CloudServe EC2 instance(s) to avoid idle compute charges.

.DESCRIPTION
  By default the instances are discovered by tag (Project=cloudserve, set by
  Terraform), so no instance IDs are stored in the repository.
  Pass -InstanceIds to target specific instances instead (for example the
  separately managed Jenkins server).

.EXAMPLE
  ./stop-ec2.ps1
  ./stop-ec2.ps1 -InstanceIds i-0123456789abcdef0
#>
param(
    [string[]]$InstanceIds,
    [string]$Region = "ap-south-1",
    [string]$ProjectTag = "cloudserve"
)

if (-not $InstanceIds) {
    $InstanceIds = (aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:Project,Values=$ProjectTag" "Name=instance-state-name,Values=running,pending" `
        --query "Reservations[].Instances[].InstanceId" `
        --output text) -split "\s+" | Where-Object { $_ }
}

if (-not $InstanceIds) {
    Write-Host "No running instances found with tag Project=$ProjectTag." -ForegroundColor Yellow
    return
}

foreach ($instanceId in $InstanceIds) {

    Write-Host "`nChecking EC2 instance: $instanceId"

    $status = aws ec2 describe-instances `
        --instance-ids $instanceId `
        --region $Region `
        --query "Reservations[0].Instances[0].State.Name" `
        --output text

    if ($LASTEXITCODE -ne 0) {
        Write-Host "Failed to get status for $instanceId" -ForegroundColor Red
        continue
    }

    if ($status -eq "stopped") {
        Write-Host "$instanceId is already stopped." -ForegroundColor Yellow
    }
    elseif ($status -eq "running") {
        Write-Host "Stopping $instanceId..." -ForegroundColor Cyan

        aws ec2 stop-instances `
            --instance-ids $instanceId `
            --region $Region

        if ($LASTEXITCODE -eq 0) {
            Write-Host "Stop request sent for $instanceId." -ForegroundColor Green
        }
        else {
            Write-Host "Failed to stop $instanceId." -ForegroundColor Red
        }
    }
    else {
        Write-Host "$instanceId is currently: $status" -ForegroundColor Yellow
        Write-Host "It may be transitioning. Run the script again later."
    }
}
