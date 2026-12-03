# Terraform AWS Cloud Security Lab

Infrastructure-as-Code security lab built with Terraform and AWS. The project demonstrates private networking, IAM least privilege, encryption, centralized audit logging, and security review using Checkov.

> **Scope:** This is a learning and portfolio environment, not a production-ready reference architecture. The current Terraform changes have passed static validation; deployment and runtime validation of those latest changes remain pending.

## Architecture

```mermaid
flowchart TB
    Internet((Internet))
    subgraph AWS["AWS Account"]
      subgraph VPC["VPC"]
        IGW[Internet Gateway]
        subgraph PUB["Public Subnet"]
          NAT[NAT Gateway / Elastic IP]
          PRT[Public Route Table]
        end
        subgraph PRIV["Private Subnet"]
          EC2["EC2: Amazon Linux 2023 / Nginx\nNo public IP / No inbound SG rules"]
          RT[Private Route Table]
          VPCE[S3 Gateway VPC Endpoint]
        end
      end
      S3APP[(Private S3 Application Bucket)]
      S3AUDIT[(CloudTrail Audit Bucket)]
      S3ACCESS[(S3 Server Access Logs Bucket)]
      CW[CloudWatch Logs / Alarms]
      CT[CloudTrail]
      SSM[Systems Manager / Parameter Store]
      SM[Secrets Manager]
      KMS[AWS KMS Keys]
      STATE[(Encrypted S3 Terraform Backend)]
    end
    PRT --> IGW
    NAT --> IGW
    RT -->|Default outbound route| NAT
    RT --> VPCE
    EC2 --- RT
    VPCE -->|GetObject scoped to application bucket| S3APP
    EC2 -.->|IAM-authorized AWS API access| SSM
    EC2 -.-> SM
    CT --> S3AUDIT
    CT --> CW
    VPC -->|VPC Flow Logs| CW
    S3APP -->|Server access logging| S3ACCESS
    S3AUDIT -->|Server access logging| S3ACCESS
    KMS -.-> S3APP
    KMS -.-> S3AUDIT
    KMS -.-> CW
    KMS -.-> SM
```

The EC2 instance is in the **private subnet** and explicitly has **no public IP**. Its security group has **no inbound rules**, so the Nginx service is **not a public website**. The public subnet hosts the NAT Gateway used for outbound connectivity from the private subnet. The S3 Gateway VPC Endpoint is associated with the private route table and its policy allows `s3:GetObject` only for objects in the application bucket; it is not a substitute for IAM and bucket-level access controls.

## Infrastructure

| Area | Terraform implementation |
| --- | --- |
| Networking | VPC, public/private subnets, Internet Gateway, NAT Gateway, Elastic IP, route tables |
| Compute | Amazon Linux 2023 EC2 (`t3.micro`), Nginx bootstrap, encrypted root EBS volume |
| Network security | EC2 without public IP or inbound security-group rules; restricted default security group |
| Identity | EC2 instance profile and scoped IAM permissions; no long-lived keys in instance configuration |
| Private S3 access | Gateway VPC Endpoint on the private route table with application-bucket read scope |
| Data protection | S3 public access blocks, versioning, encryption, KMS keys, lifecycle rules |
| Secrets/config | Secrets Manager for application secrets; SSM Parameter Store for non-sensitive environment configuration |
| Audit | Multi-region CloudTrail, log file validation, encrypted audit destination, SNS topic |
| Network visibility | VPC Flow Logs (`ALL` traffic) delivered to a KMS-encrypted CloudWatch Log Group |
| Monitoring | CloudWatch log groups and alarms defined in Terraform |
| State | S3 backend configured with encryption and native lockfile locking |

### EC2 security design

- Amazon Linux 2023 AMI selected from the AWS-owned image catalog.
- IMDSv2 enforced (`http_tokens = "required"`).
- Encrypted EBS root device and EC2 detailed monitoring enabled.
- No public IP and no security-group ingress; administrative access is designed around Systems Manager rather than public SSH. Actual Session Manager connectivity requires working agent, IAM permissions, and network access and should be verified separately.
- Outbound security-group traffic is currently unrestricted (`0.0.0.0/0`, all protocols); this is a documented hardening opportunity.
- `ignore_changes = [ami]` avoids replacement due solely to new AMI discovery. It does **not** constitute automatic operating-system patching.

## Logging, encryption, and retention

### CloudTrail

CloudTrail is configured for multi-region auditing with log-file validation, a KMS-encrypted audit destination, and an SNS notification topic. The audit bucket has versioning and lifecycle rules. Its noncurrent object versions become eligible for expiration after 365 days; this is **not** a 365-day retention guarantee or expiration policy for current object versions.

### S3 server access logs

The application and CloudTrail buckets deliver S3 server access logs to a dedicated bucket. The destination uses **SSE-S3 (`AES256`)**, as required for compatibility with S3 Server Access Logging. The bucket has public access blocking, bucket-owner-enforced object ownership, versioning, scoped write permissions for the S3 logging service, and lifecycle management for noncurrent versions and incomplete multipart uploads.

### VPC Flow Logs

VPC Flow Logs are configured at VPC scope for `ALL` traffic. Logs are sent to `/aws/vpc/flow-logs` in CloudWatch Logs with **365 days** of retention and a dedicated KMS key. The KMS key policy restricts the CloudWatch Logs service's use of the key by encryption context for that log group.

### Application and infrastructure monitoring

Terraform includes CloudWatch alarms and log-group resources. Static checks do not establish that log ingestion, agent bootstrap, alarm notifications, or end-to-end observability have been verified in a live deployment. Runtime verification for the latest changes is pending.

## Terraform state

The S3 backend is configured in `backend.tf` with encryption and `use_lockfile = true` for state locking. Backend bucket access controls, actual encryption configuration, and historical state migration require separate AWS-side verification. Never commit `terraform.tfstate`, backups, `.tfvars` containing sensitive data, or credentials.

## Security scanning and decisions

**Latest local baseline (Checkov 3.4.14, Terraform framework):**

| Result | Checks |
| --- | ---: |
| Passed | 238 |
| Failed | 24 |
| Skipped | 0 |

The 24 findings are **not** automatically equivalent to 24 exploitable vulnerabilities. They require contextual review. Security decisions and outstanding work are recorded in:

- [`docs/checkov-findings.md`](docs/checkov-findings.md) — exceptions, residual risk, and pending controls.
- [`docs/kms-security-review.md`](docs/kms-security-review.md) — KMS policy review.

Examples of contextual decisions:

- The SSM environment parameter uses `String` for the non-sensitive value `production`.
- The S3 server access log destination uses SSE-S3 for service compatibility, rather than forcing SSE-KMS solely to satisfy a generic policy.
- KMS key-policy wildcards require evaluation in their **key-policy context**; the IAM/KMS findings have not all been formally closed.

**Outstanding improvements** include reviewing remaining IAM/KMS findings individually, evaluating Secrets Manager automatic rotation, narrowing EC2 egress where feasible, and deciding whether event notifications or cross-region replication are warranted. No Checkov findings have been silently suppressed.

## Validation

The following local static checks have been reported as successful:

```bash
terraform fmt -check -recursive
terraform validate
git diff --check
```

Run the security scan locally:

```bash
checkov -d . --framework terraform --compact
```

These are **static checks**. They do not prove that resources are deployed, that AWS integration is operational, or that the latest changes have been tested with `terraform apply`.

## Safe reproduction

**Prerequisites:** Terraform, AWS provider-compatible credentials if provisioning is intended, and Checkov for local security scanning. Review expected AWS charges and permissions before provisioning.

To inspect and validate configuration without provisioning AWS resources:

```bash
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
checkov -d . --framework terraform --compact
```

Do not run `terraform apply`, `terraform destroy`, or migrate backend state casually. Confirm the AWS account, region, remote state, variables, and expected cost first. Use the correct state and a reviewed plan for any deployment or teardown.

## Costs and cleanup considerations

This lab can generate **real AWS costs**, particularly for the NAT Gateway, Elastic IP/public IPv4 usage, EC2, KMS keys, CloudWatch Logs, S3 storage/requests, and monitoring. A stopped EC2 instance does not stop all network or storage charges. Backend state resources and retained log buckets may outlive application resources. Confirm cleanup using the correct Terraform state and inspect remaining AWS resources manually after any authorized teardown.

## Project structure

```text
.
├── backend.tf                # Remote state and locking
├── main.tf                   # Provider, VPC, subnets, routes, NAT
├── ec2.tf                    # Private EC2 and bootstrap
├── security.tf               # Security groups
├── endpoints.tf              # S3 Gateway VPC Endpoint
├── iam.tf                    # Instance role and IAM permissions
├── parameters.tf             # SSM Parameter Store
├── secrets.tf                # Secrets Manager and KMS
├── s3.tf                     # Application bucket and lifecycle
├── s3-access-logs.tf         # S3 access log destination and sources
├── cloudtrail.tf             # CloudTrail, audit storage, notifications
├── cloudwatch.tf             # Log groups and CloudWatch alarms
├── flow-logs.tf              # VPC Flow Logs and KMS
├── outputs.tf                # VPC and private subnet IDs
├── variables.tf              # Configurable variables
└── docs/
    ├── checkov-findings.md
    └── kms-security-review.md
```

## Technology stack

Terraform · AWS VPC · EC2 · Amazon Linux 2023 · Nginx · IAM · Systems Manager · S3 · KMS · Secrets Manager · CloudTrail · CloudWatch · VPC Flow Logs · Checkov · Git/GitHub


## Runtime Validation

See [Runtime Validation and Evidence](docs/runtime-validation.md)
for verified checks, deployment limitations, and the future
AWS runtime testing plan.