# Infrastructure Teardown and Validation

## Overview

This document describes the controlled decommissioning of the Terraform AWS Cloud Security Lab.

The objective was to remove the lab infrastructure while preserving the remote Terraform backend and available local audit backups.

## Environment

- Cloud provider: AWS
- Region: sa-east-1
- Infrastructure as Code: Terraform
- Authentication: AWS IAM Identity Center (SSO)
- Terraform workspace: default
- Remote state backend: Amazon S3

## Pre-Destroy Preparation

1. Verified the AWS account and SSO credentials.
2. Confirmed the Terraform workspace and remote backend.
3. Exported a local backup of the Terraform state.
4. Stopped the dedicated CloudTrail trail.
5. Downloaded available CloudTrail audit logs.
6. Disabled S3 server access logging.
7. Downloaded available S3 access logs.
8. Removed object versions and delete markers from the lab buckets.
9. Verified that all three lab buckets were empty.
10. Generated and reviewed a Terraform destroy plan.

## Terraform Destroy

Commands executed:

    terraform plan -destroy -out=destroy.tfplan
    terraform apply destroy.tfplan

Execution result:

    Apply complete! Resources: 0 added, 0 changed, 49 destroyed.

## Removed Infrastructure

- VPC, subnets, route tables, and Internet Gateway
- Security groups and associated rules
- S3 VPC endpoint
- Three S3 buckets and related configurations
- Dedicated CloudTrail trail
- CloudWatch log groups and VPC Flow Logs
- IAM roles, policies, attachments, and instance profile
- SNS notification resources
- SSM Parameter Store parameter
- Secrets Manager secret (scheduled for deletion)

## Post-Destroy Validation

The following command returned no managed resources:

    terraform state list

Additional checks in sa-east-1 returned:

| Resource category | Result |
|---|---|
| EC2 instances | None found |
| Available EBS volumes | None found |
| Active NAT Gateways | None found |
| Allocated Elastic IPs | None found |
| Account-owned EBS snapshots | None found |

## Preserved Resources and Evidence

The remote Terraform state S3 bucket was preserved and verified as accessible after the destroy operation.

Local Terraform state and available audit-log backups were retained outside version control.

The audit-log backups were compared against available S3 object inventories. Complete cryptographic verification of all historical audit records was not established.

## Limitations

The checks cover Terraform-managed infrastructure and selected resource categories in sa-east-1.

They do not constitute a complete account-wide or multi-region security or billing audit.

AWS billing should be reviewed separately for residual charges.

## Security Practices

- AWS SSO authentication instead of long-lived IAM access keys
- Remote state stored separately from laboratory resources
- Saved destroy plan reviewed before execution
- Sensitive local files excluded from Git
- Versioned S3 objects removed before bucket deletion
- Post-destroy infrastructure verification

## Outcome

Terraform successfully destroyed 49 managed resources.

No managed resources remained in the Terraform state, and the remote backend was preserved.

The infrastructure code remains available for future deployments.
