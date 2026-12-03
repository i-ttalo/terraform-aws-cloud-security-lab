# Runtime Validation and Evidence

## Validation Scope

This repository is an AWS Cloud Security learning lab built with Terraform.

The original AWS account used for this lab is no longer available. Therefore, the current infrastructure cannot be queried or redeployed in that account.

This document distinguishes verified static checks, previously performed experiments, and runtime checks that remain unverified for the latest configuration.

## Verified Static Checks

- `terraform fmt -check -recursive` — passed.
- `terraform validate` — passed.
- Checkov 3.4.14 — 238 passed checks and 24 known findings.
- Checkov baseline — existing findings recognized; exit code 0.
- Negative security test — an intentionally insecure S3 bucket produced 7 new findings and exit code 1.
- GitHub Actions — Terraform CI and Checkov Security Scan passed after baseline integration.

## Architecture Defined in Terraform

The configuration includes:

- A VPC with public and private subnets.
- An Internet Gateway and a NAT Gateway in the public subnet.
- A private route table using the NAT Gateway for default outbound traffic.
- An EC2 instance running Amazon Linux 2023 and Nginx in the private subnet, without a public IP address.
- Security group rules with no inbound access to the EC2 instance.
- An S3 Gateway Endpoint associated with the private route table.
- CloudTrail, VPC Flow Logs, CloudWatch, IAM, KMS, S3 and Secrets Manager resources.

These statements describe the Terraform configuration, not the currently deployed state of AWS resources.

## Runtime Validation Status

| Test | Status |
|---|---|
| AWS resource inventory | Not currently verifiable |
| EC2 instance health and Nginx service | Not currently verifiable |
| Systems Manager Session Manager connectivity | Not currently verifiable |
| EC2 outbound connectivity through NAT Gateway | Not currently verifiable |
| S3 access through VPC Gateway Endpoint | Not currently verifiable |
| CloudTrail event delivery and validation | Not currently verifiable |
| VPC Flow Logs ingestion | Not currently verifiable |
| CloudWatch agent and alarm behavior | Not currently verifiable |

Historical deployment or testing activities should only be treated as verified evidence when the corresponding commands, logs, or screenshots are available.

## Limitations and Residual Risks

- The original AWS account is unavailable.
- Recent Terraform changes were not validated through a live `terraform apply`.
- The EC2 security group allows unrestricted outbound traffic.
- Automatic Secrets Manager rotation remains an improvement to evaluate.
- Known Checkov findings are tracked in `docs/checkov-findings.md`.
- A Checkov baseline prevents known findings from blocking the pipeline; it does not remediate them.

## Future Runtime Verification

With a properly authorized AWS environment, a future validation should:

1. Review account, region, Terraform backend, state, permissions, and expected costs.
2. Inspect the execution plan before deployment.
3. Verify EC2 networking, SSM connectivity, Nginx operation, and NAT routing.
4. Verify S3 Gateway Endpoint behavior and access restrictions.
5. Verify CloudTrail, VPC Flow Logs, KMS and CloudWatch integration.
6. Collect redacted evidence.
7. Tear down the lab using the correct Terraform state after reviewing the destroy plan.

**No live AWS deployment was performed as part of this final documentation review.**
