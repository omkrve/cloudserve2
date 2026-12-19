<#
.SYNOPSIS
  Starts all CloudServe EC2 instances (app server and Jenkins server).

.DESCRIPTION
  Instances are discovered by tag (Project=cloudserve), so no instance IDs are
  stored in the repository:
    - the app server gets this tag from Terraform (default_tags)
    - the Jenkins server is created separately, so tag it once:
        aws ec2 create-tags --resources <jenkins-instance-id> --region ap-south-1 `
          --tags Key=Project,Value=cloudserve Key=Role,Value=jenkins
  After starting, the script waits until the instances are running and prints
  their new public IP addresses (they change on every start unless an Elastic
  IP is attached). Use -NoWait to skip this.
  Pass -InstanceIds to target specific instances instead.

.EXAMPLE
  ./start-ec2.ps1
  ./start-ec2.ps1 -NoWait
#>
param(
    [string[]]$InstanceIds,
    [string]$Region = "ap-south-1",
    [string]$ProjectTag = "cloudserve",
    [switch]$NoWait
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

Write-Host "Found $($InstanceIds.Count) instance(s) to check."

$started = @()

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

    if ($status -eq "running") {
        Write-Host "$name is already running." -ForegroundColor Yellow
    }
    elseif ($status -eq "stopped") {
        Write-Host "Starting $name..." -ForegroundColor Cyan

        aws ec2 start-instances `
            --instance-ids $instanceId `
            --region $Region | Out-Null

        if ($LASTEXITCODE -eq 0) {
            Write-Host "Start request sent for $name." -ForegroundColor Green
            $started += $instanceId
        }
        else {
            Write-Host "Failed to start $name." -ForegroundColor Red
        }
    }
    else {
        Write-Host "$name is currently: $status" -ForegroundColor Yellow
        Write-Host "Please wait until the instance reaches stopped or running state."
    }
}

if ($started.Count -gt 0 -and -not $NoWait) {
    Write-Host "`nWaiting for instances to reach the running state..." -ForegroundColor Cyan
    aws ec2 wait instance-running --instance-ids $started --region $Region

    Write-Host "`nRunning instances and their current public IPs:" -ForegroundColor Green
    aws ec2 describe-instances `
        --instance-ids $started `
        --region $Region `
        --query "Reservations[].Instances[].[Tags[?Key=='Name']|[0].Value,State.Name,PublicIpAddress]" `
        --output table

    Write-Host "Note: the public IPs changed. If GitHub's webhook points at the Jenkins IP, update it." -ForegroundColor Yellow
}