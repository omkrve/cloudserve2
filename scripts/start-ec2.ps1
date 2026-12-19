<#
.SYNOPSIS
  Starts the CloudServe EC2 instance(s).

.DESCRIPTION
  By default the instances are discovered by tag (Project=cloudserve, set by
  Terraform), so no instance IDs are stored in the repository.
  Pass -InstanceIds to target specific instances instead (for example the
  separately managed Jenkins server).

.EXAMPLE
  ./start-ec2.ps1
  ./start-ec2.ps1 -InstanceIds i-0123456789abcdef0
#>
param(
    [string[]]$InstanceIds,
    [string]$Region = "ap-south-1",
    [string]$ProjectTag = "cloudserve"
)

if (-not $InstanceIds) {
    $InstanceIds = (aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:Project,Values=$ProjectTag" "Name=instance-state-name,Values=stopped,stopping" `
        --query "Reservations[].Instances[].InstanceId" `
        --output text) -split "\s+" | Where-Object { $_ }
}

if (-not $InstanceIds) {
    Write-Host "No stopped instances found with tag Project=$ProjectTag." -ForegroundColor Yellow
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

    if ($status -eq "running") {
        Write-Host "$instanceId is already running." -ForegroundColor Yellow
    }
    elseif ($status -eq "stopped") {
        Write-Host "Starting $instanceId..." -ForegroundColor Cyan

        aws ec2 start-instances `
            --instance-ids $instanceId `
            --region $Region

        if ($LASTEXITCODE -eq 0) {
            Write-Host "Start request sent for $instanceId." -ForegroundColor Green
        }
        else {
            Write-Host "Failed to start $instanceId." -ForegroundColor Red
        }
    }
    else {
        Write-Host "$instanceId is currently: $status" -ForegroundColor Yellow
        Write-Host "Please wait until the instance reaches stopped or running state."
    }
}
