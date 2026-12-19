# CloudServe: Terraform Teardown Runbook

## Purpose

Safely remove the AWS infrastructure that Terraform manages for CloudServe, for example to stop all charges after a demonstration. The environment can be recreated at any time with `terraform apply`.

## Resources managed by Terraform

- VPC, public subnet, internet gateway, route table and association
- Web security group
- EC2 instance, IAM role, policy attachments and instance profile
- SNS alerts topic and CloudWatch high-CPU alarm

Resources created outside Terraform (the ECR repository, SSM parameters, the GitHub OIDC role and the Jenkins server) are **not** removed by this procedure and must be cleaned up separately if no longer needed.

To pause without destroying anything, stop the instance instead (`scripts/stop-ec2.ps1`). A stopped instance only incurs storage cost.

## Pre-teardown checks

1. Confirm the AWS account and region (`aws sts get-caller-identity`, `ap-south-1`).
2. Back up the Terraform state securely. It can contain sensitive values.
3. Check whether the instance holds data worth keeping (the SQLite database in `/var/lib/cloudserve/data` and uploaded attachments in `/var/lib/cloudserve/uploads`).
4. Check that no other application depends on these resources.
5. Review the destroy plan in full before applying it.

## Teardown

```powershell
cd terraform
terraform init
terraform validate
terraform plan -destroy -out=destroy.tfplan
terraform show destroy.tfplan
```

After reviewing the plan:

```powershell
terraform apply destroy.tfplan
```

This permanently deletes the listed infrastructure.

## Post-teardown verification

<<<<<<< HEAD
The apply command can permanently delete infrastructure and associated resources. Do not run it while CloudServe is still needed for demonstration or assessment.



\## 5. Post-teardown verification



After an approved teardown:



\- Confirm that the intended EC2 instance and networking resources were removed.

\- Verify the status of the associated CloudWatch alarm and SNS topic.

\- Check the AWS console for resources that Terraform did not manage.

\- Review the final Terraform state and any AWS billing or cost reports.

\- Retain required project evidence and backups securely.



\## 6. Recovery and configuration consistency



If a deployment or teardown fails, inspect the Terraform output and AWS resource status before retrying. Avoid manual changes that cause configuration drift. Use a fresh Terraform plan to assess the actual state before making further changes.

s
=======
- Confirm the EC2 instance and networking resources no longer exist in the AWS console.
- Confirm the CloudWatch alarm and SNS topic are gone.
- Look for resources Terraform did not manage (ECR images, SSM parameters).
- Review the AWS billing dashboard over the next day.
>>>>>>> 583a560 (ci: add pytest suite, remove hardcoded IDs, add README and license)

## If something fails

Read the Terraform error and check the real state of the affected resource in AWS before retrying. Avoid manual console changes that cause drift, and run a fresh `terraform plan` to see the actual state before continuing.
