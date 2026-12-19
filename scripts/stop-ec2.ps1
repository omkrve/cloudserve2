<#
.SYNOPSIS
  Stops all CloudServe EC2 instances (app server and Jenkins server) to avoid
  idle compute charges.

.DESCRIPTION
  Instances are discovered by tag (Project=cloudserve), so no instance IDs are
  stored in the repository:
    - the app server gets this tag from Terraform (default_tags)
    - the Jenkins server is created separately, so tag it once:
        aws ec2 create-tags --resources <jenkins-instance-id> --region ap-south-1 `
          --tags Key=Project,Value=cloudserve Key=Role,Value=jenkins
  Pass -InstanceIds to target specific instances instead.

.EXAMPLE
  ./stop-ec2.ps1
  ./stop-ec2.ps1 -InstanceIds i-0123456789abcdef0,i-0fedcba9876543210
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

Write-Host "Found $($InstanceIds.Count) instance(s) to check."

foreach ($instanceId in $InstanceIds) {

    $name = aws ec2 describe-instances `
        --instance-ids $instanceId `
        --region $Region `
        --query "Reservations[0].Instances[0].Tags[?Key=='Name']|[0].Value" `
        --output text

    Write-Host "`nChecking EC2 instance: $name ($instanceId)"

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
        Write-Host "$name is already stopped." -ForegroundColor Yellow
    }
    elseif ($status -eq "running") {
        Write-Host "Stopping $name..." -ForegroundColor Cyan

        aws ec2 stop-instances `
            --instance-ids $instanceId `
            --region $Region | Out-Null

        if ($LASTEXITCODE -eq 0) {
            Write-Host "Stop request sent for $name." -ForegroundColor Green
        }
        else {
            Write-Host "Failed to stop $name." -ForegroundColor Red
        }
    }
    else {
        Write-Host "$name is currently: $status" -ForegroundColor Yellow
        Write-Host "It may be transitioning. Run the script again later."
    }
}