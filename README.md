# Terraform AWS Cloud Security Lab

[![Terraform CI](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/actions/workflows/terraform-ci.yml/badge.svg?branch=main)](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/actions/workflows/terraform-ci.yml)
[![Checkov Security Scan](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/actions/workflows/checkov.yml/badge.svg?branch=main)](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/actions/workflows/checkov.yml)
[![Terraform Test](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/actions/workflows/terraform-test.yml/badge.svg?branch=main)](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/actions/workflows/terraform-test.yml)
![Terraform](https://img.shields.io/badge/Terraform-%E2%89%A5%201.11-7B42BC?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-sa--east--1-FF9900?logo=amazonaws&logoColor=white)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**José Ítalo**, Junior DevOps / Cloud / Security engineer, **open to roles**. · [GitHub](https://github.com/i-ttalo)

An AWS environment written entirely in Terraform. I started with a basic web server open to the internet, then hardened it step by step using cloud security practices: private networking, least-privilege IAM, encryption with customer-managed KMS keys, centralized audit logging, and a DevSecOps pipeline that blocks insecure infrastructure before it is merged.

> **In short:** 68 Terraform resource blocks · 16 security-hardening commits, one fix each · CI that runs `fmt`, `validate`, Checkov and 19 security-property tests on every pull request · documented security decisions and residual risks.

---

## What this project shows

| Skill | Where to see it |
| --- | --- |
| **Infrastructure as Code** | `.tf` files split by concern, remote S3 state with native locking, pinned Terraform and provider versions |
| **Cloud networking** | VPC with public and private subnets, NAT Gateway, route tables, S3 Gateway VPC Endpoint |
| **Identity and access** | EC2 instance role with resource-scoped permissions, no SSH or long-lived keys, access through SSM Session Manager |
| **Data protection** | 6 customer-managed KMS keys with rotation and explicit key policies; encrypted S3, EBS, CloudWatch Logs, SNS and Secrets Manager |
| **Detection and audit** | Multi-region CloudTrail with log file validation, VPC Flow Logs, S3 server access logs, CloudWatch alarms |
| **DevSecOps / CI** | GitHub Actions running Terraform checks, a Checkov security gate with a baseline, and security-property tests |
| **Testing as code** | `terraform test` with a mocked AWS provider: 19 assertions on IMDSv2, encryption, KMS rotation, CloudTrail, Flow Logs, S3 protection and IAM scope. Runs in CI with no AWS credentials |
| **Security review** | Triage of every Checkov finding: fixed, accepted with a reason, or tracked ([docs](docs/)) |
| **Git workflow** | Feature branches, pull requests, Conventional Commits, one change per commit |

---

## Architecture

```mermaid
flowchart TB
    Internet((Internet))
    subgraph AWS["AWS Account (sa-east-1)"]
      subgraph VPC["VPC 10.0.0.0/16"]
        IGW[Internet Gateway]
        subgraph PUB["Public Subnet"]
          NAT[NAT Gateway + Elastic IP]
        end
        subgraph PRIV["Private Subnet"]
          EC2["EC2 · Amazon Linux 2023 · Nginx<br/>no public IP · no inbound rules · IMDSv2"]
        end
        PRT["Private Route Table<br/>0.0.0.0/0 → NAT<br/>S3 prefix list → endpoint"]
        VPCE[S3 Gateway Endpoint]
      end
      S3APP[(App bucket<br/>SSE-KMS)]
      S3AUDIT[(CloudTrail bucket<br/>SSE-KMS)]
      S3ACCESS[(Access-log bucket<br/>SSE-S3)]
      CT[CloudTrail<br/>multi-region]
      CW[CloudWatch Logs<br/>+ Alarms]
      SNS[SNS<br/>encrypted]
      SSM[SSM Session Manager<br/>+ Parameter Store]
      SM[Secrets Manager]
    end
    Internet --> IGW
    NAT --> IGW
    PRIV -->|associated| PRT
    PRT -->|default route| NAT
    PRT -->|S3 traffic| VPCE
    VPCE -->|GetObject, app bucket only| S3APP
    EC2 -.->|IAM role| SSM
    EC2 -.->|IAM role| SM
    CT --> S3AUDIT
    CT --> CW
    CT --> SNS
    VPC -->|Flow Logs: ALL traffic| CW
    S3APP --> S3ACCESS
    S3AUDIT --> S3ACCESS
```

**How it works:** the web server runs in a **private subnet with no public IP and no inbound security-group rules**, so nothing on the internet can reach it. Administrators connect through **SSM Session Manager**. The private route table sends general outbound traffic to the NAT Gateway, and sends S3 traffic to the Gateway Endpoint, which is attached to the route table rather than the subnet. CloudTrail records configured AWS API activity, while VPC Flow Logs collect network flow metadata for the configured traffic types.

---

## Hardening history

The first version ([`caf1327`](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/commit/caf1327)) had a **public EC2 instance with HTTP open to `0.0.0.0/0` and SSH ingress**. I fixed it one issue at a time, in 16 security commits. These are the most important:

| Before | After | Risk reduced |
| --- | --- | --- |
| SSH (22) open in the security group | SSH removed; access through SSM Session Manager | Exposed management port, brute force, key sprawl |
| EC2 in a public subnet, HTTP from anywhere | EC2 in a private subnet, no ingress, NAT for egress | Direct internet exposure |
| IMDSv1 allowed | **IMDSv2 required** (`http_tokens = "required"`) | SSRF-based credential theft (Capital One-style) |
| Default VPC security group allows traffic | Default SG locked down (no rules) | Resources accidentally attached to a permissive SG |
| Single-region CloudTrail, no validation | Multi-region trail + log file validation | Blind spots in unused regions, log tampering |
| No network visibility | VPC Flow Logs (`ALL`), 365-day retention, KMS-encrypted | Undetected lateral movement or exfiltration |
| Unencrypted data at rest | EBS, S3, logs and SNS encrypted with KMS, automatic key rotation | Data exposure from volumes, snapshots and buckets |

The full list of all 16 commits, with dates and hashes, is in **[docs/hardening-history.md](docs/hardening-history.md)**.

---

## DevSecOps pipeline

Every pull request runs three workflows:

```mermaid
flowchart LR
    PR[Pull Request] --> A[terraform fmt -check]
    A --> B[terraform init -backend=false]
    B --> C[terraform validate]
    PR --> D[Checkov scan<br/>with baseline]
    PR --> E[terraform test<br/>mocked AWS provider]
    C --> M{All green?}
    D --> M
    E --> M
    M -->|yes| Merge[Merge to main]
    M -->|no| Block[PR blocked]
```

- **[`terraform-ci.yml`](.github/workflows/terraform-ci.yml)** checks formatting and validates the configuration with Terraform 1.16.5. It needs no cloud credentials (`-backend=false`) and runs with `contents: read` permissions only.
- **[`checkov.yml`](.github/workflows/checkov.yml)** runs Checkov with a **[baseline](.checkov.baseline)**. Findings that are already known and reviewed are tolerated, and **any new misconfiguration fails the build**.
- **[`terraform-test.yml`](.github/workflows/terraform-test.yml)** runs the [security-property tests](tests/security.tftest.hcl) against a mocked AWS provider.

**I tested that the gates actually block bad changes:**
- I pushed a deliberately misformatted file (PR #6), and the CI failed as expected.
- I tested the Checkov security gate locally by introducing an intentionally insecure S3 bucket. Checkov detected 7 new findings and returned exit code 1, confirming that the baseline does not suppress new violations.

---

## Security-property tests

`tests/security.tftest.hcl` uses `terraform test` with a **mocked AWS provider**, so it runs in CI without an AWS account. It asserts that the planned configuration keeps the main controls, and fails the build if someone removes one:

| Area | What is asserted |
| --- | --- |
| EC2 and network | IMDSv2 required, encrypted root volume, no auto-assigned public IPs |
| Audit and logging | CloudTrail multi-region with log file validation and KMS, Flow Logs capture `ALL` traffic, 365-day retention, encrypted log groups |
| Encryption | Rotation enabled on all 6 KMS keys, encrypted SNS topic, Secrets Manager uses a customer-managed key |
| S3 | Public access blocked, versioning enabled and SSE-KMS on the app and CloudTrail buckets, access logs delivered to the dedicated bucket |
| IAM | EC2 role policies contain no `Resource: *` |

**What this does not prove:** the provider is mocked, so these tests check the *configuration*, not how the resources behave in a real AWS account. They complement Checkov and static validation, and do not replace a live deployment (see the [roadmap](#roadmap)).

---

## Security findings and decisions

**Checkov 3.4.14, local run on 2026-12-02: 238 passed, 24 failed.**

None of the 24 failures is hidden. The code has no `skip-check` comments and no inline suppressions. All 24 are listed in [`.checkov.baseline`](.checkov.baseline) so they don't block CI, and each one is documented below. The baseline only stops *new* findings from being merged. It does not fix the existing ones.

| Finding | Decision | Reason |
| --- | --- | --- |
| `CKV_AWS_145`: access-log bucket not KMS-encrypted | **Accepted** | S3 Server Access Logging does not support SSE-KMS on the destination bucket, so SSE-S3 is required |
| `CKV2_AWS_34`: SSM parameter not encrypted | **Accepted** | The value (`production`) is not sensitive. Real secrets live in Secrets Manager |
| `CKV_AWS_109/111/356`: `kms:*` in key policies | **Reviewed, kept open** | This is the standard key-policy statement that delegates key management to IAM. Residual risk documented in the [KMS review](docs/kms-security-review.md) |
| `CKV2_AWS_57`: no secret rotation | **Tracked** | Needs a rotation Lambda. Listed in the roadmap |
| `CKV_AWS_144`, `CKV2_AWS_62`: no replication or event notifications | **Deferred** | Cost and complexity are not justified for a lab |

The KMS findings affect **5 key policies**. The 6th key (CloudTrail S3 encryption) has an inline policy that the Checkov checks above don't flag.

Detailed write-ups:
- [docs/hardening-history.md](docs/hardening-history.md): every security commit
- [docs/checkov-findings.md](docs/checkov-findings.md): exceptions and residual risk
- [docs/kms-security-review.md](docs/kms-security-review.md): audit of the five flagged KMS key policies
- [docs/runtime-validation.md](docs/runtime-validation.md): what has and has not been verified

---

## Project status

| Check | Status |
| --- | --- |
| `terraform fmt` / `validate` | ✅ Passing in CI |
| Checkov security gate | ✅ Passing (no new findings) |
| Security-property tests (`terraform test`, mocked provider) | ✅ Passing in CI |
| Negative tests of the CI gates | ✅ Pipeline blocked the bad changes |
| Live `terraform apply` of the latest version | ⚠️ Not verified |

The original AWS account used for this lab is **no longer available**. The early versions were deployed there, but the later hardening changes were validated with static checks and mocked tests only. The [roadmap](#roadmap) shows how I plan to get runtime evidence without depending on an AWS account.

---

## Run it locally (no AWS account needed)

Requirements: Terraform ≥ 1.11 (CI uses 1.16.5) and Python 3.

```bash
git clone https://github.com/i-ttalo/terraform-aws-cloud-security-lab.git
cd terraform-aws-cloud-security-lab

terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform test      # security-property tests, no AWS credentials needed

pip install checkov
checkov -d . --framework terraform --baseline .checkov.baseline --compact
```

The numbers in this README can be checked with:

```bash
grep -h '^resource "' *.tf | wc -l                    # 68 resource blocks
grep -h '^resource "aws_kms_key"' *.tf | wc -l       # 6 KMS keys
git log --format=%s | grep -E '^(fix|security):'     # hardening commits (see docs/hardening-history.md)
checkov -d . --framework terraform --compact --quiet  # full scan without the baseline
```

> ⚠️ **Cost warning:** `terraform apply` creates billable resources (NAT Gateway, Elastic IP, KMS keys, CloudWatch Logs, EC2). Review the plan, the AWS account and the region first, and run `terraform destroy` with the correct state when you finish.

---

## Repository layout

```text
.
├── main.tf             # Terraform/provider versions, VPC, subnets, IGW, NAT, route tables
├── backend.tf          # Remote state on S3 with encryption + native lockfile
├── variables.tf        # Region and CIDR inputs
├── outputs.tf          # VPC and subnet IDs
├── ec2.tf              # Private EC2 (IMDSv2, encrypted EBS, Nginx bootstrap)
├── security.tf         # Security groups + locked-down default SG
├── iam.tf              # Instance role, scoped S3/KMS access, SSM core policy
├── endpoints.tf        # S3 Gateway VPC Endpoint with restrictive policy
├── s3.tf               # App bucket: KMS, versioning, lifecycle, public access block
├── s3-access-logs.tf   # Dedicated S3 server-access-log bucket
├── secrets.tf          # Secrets Manager + dedicated KMS key
├── parameters.tf       # SSM Parameter Store (non-sensitive config)
├── cloudtrail.tf       # Multi-region trail, audit bucket, encrypted SNS
├── cloudwatch.tf       # Alarms, CloudTrail log group, KMS key + IAM role
├── flow-logs.tf        # VPC Flow Logs with KMS and least-privilege role
├── tests/              # terraform test: security-property assertions (mocked provider)
├── .checkov.baseline   # Reviewed findings tolerated by the CI gate
├── .github/workflows/  # Terraform CI + Checkov scan + Terraform test
└── docs/               # Hardening history, security reviews, validation evidence
```

---

## Roadmap

**Evidence without a live AWS account**
- [x] Add `terraform test` with `mock_provider` to check security properties in CI
- [ ] Run `terraform apply` against LocalStack in CI for an end-to-end deployment test
- [ ] Add `tflint` and a `terraform plan` artifact to the pipeline

**Security improvements**
- [ ] Separate KMS key administrators from key users instead of the single account-root `kms:*` statement
- [ ] Restrict EC2 egress to the required ports and destinations only
- [ ] Add VPC Interface Endpoints for SSM so management traffic does not go through NAT
- [ ] Enable Secrets Manager automatic rotation
- [ ] Connect the CloudWatch alarms to the SNS topic for notifications
- [ ] Use GitHub OIDC → AWS IAM role for keyless deployments from CI

**Runtime validation**
- [ ] Re-deploy in a fresh account and collect evidence (SSM session, Flow Logs, CloudTrail delivery). See the [test plan](docs/runtime-validation.md#future-runtime-verification)

---

## Tech stack

**Cloud:** AWS: VPC, EC2, IAM, S3, KMS, CloudTrail, CloudWatch, VPC Flow Logs, SNS, Systems Manager, Secrets Manager
**IaC:** Terraform ≥ 1.11 (AWS provider `~> 6.0`, S3 backend)
**DevSecOps:** GitHub Actions, Checkov, `terraform test`
**Other:** Git, Linux (Amazon Linux 2023, WSL/Ubuntu), Nginx

---

## About me

I'm **José Ítalo**, a junior engineer looking for my first role in **DevOps, Cloud or Cloud Security**. I built this lab to learn by doing: write the infrastructure, scan it, find the problems, fix them, and document the trade-offs.

- **GitHub:** [@i-ttalo](https://github.com/i-ttalo)

## Infrastructure Teardown

The AWS Cloud Security Lab was successfully decommissioned
using Terraform, with 49 managed resources destroyed and
the remote state backend preserved.

The process included audit-log backups, S3 cleanup,
credential validation, and post-destroy verification.

See the [Infrastructure Teardown and Validation](docs/infrastructure-teardown.md)
documentation for the complete procedure.
