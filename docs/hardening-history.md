# Hardening History

This lab started as a basic setup ([`caf1327`](https://github.com/i-ttalo/terraform-aws-cloud-security-lab/commit/caf1327)): a public EC2 instance with HTTP open to `0.0.0.0/0` and SSH ingress. It was then hardened one issue at a time, with each fix in its own commit.

## Security hardening commits (16)

| Date | Commit | Change | Risk reduced |
| --- | --- | --- | --- |
| 2026-09-11 | `a44d01a` | Remove SSH ingress from the EC2 security group | Exposed management port, brute force, SSH key sprawl |
| 2026-10-08 | `d851acc` | Enforce IMDSv2 on EC2 | SSRF-based theft of instance credentials |
| 2026-10-08 | `229f858` | Enable CloudTrail log file validation | Undetected tampering with audit logs |
| 2026-10-09 | `6cf3e41` | Enable automatic KMS key rotation | Long-lived key material |
| 2026-10-09 | `864ed4f` | Enable multi-region CloudTrail | Blind spots in unused regions |
| 2026-10-09 | `7454984` | Encrypt the EBS root volume | Data exposure via volumes and snapshots |
| 2026-10-10 | `f3134e3` | Enable detailed EC2 monitoring | Slow detection of anomalies (5 min → 1 min metrics) |
| 2026-10-10 | `032e5d9` | Encrypt VPC Flow Logs with a customer-managed KMS key | Unencrypted network metadata |
| 2026-10-13 | `05ab65d` | Add descriptions to security group rules | Unreviewable firewall rules |
| 2026-10-13 | `fc973bc` | Restrict the default VPC security group | Resources accidentally attached to a permissive SG |
| 2026-10-13 | `99c04fd` | Enable S3 bucket versioning | Irrecoverable deletion or overwrite (e.g. ransomware) |
| 2026-10-15 | `b15b7a4` | Move EC2 to a private subnet and remove public HTTP ingress | Direct internet exposure |
| 2026-10-15 | `27b0fc7` | Disable automatic public IP assignment on the public subnet | Accidental exposure of new instances |
| 2026-10-15 | `a3fd10d` | Explicitly enable EBS optimization | Storage I/O competing with network traffic |
| 2026-10-15 | `a3c4f96` | Extend VPC Flow Logs retention to 365 days | Losing evidence before an investigation |
| 2026-10-15 | `86dc315` | Encrypt CloudTrail SNS notifications with a dedicated KMS key | Unencrypted audit notifications |

Two other `fix:` commits are not counted above because they are not security changes: `58c6a69` (formatting) and `1770d03` (deprecated attribute).

## Security features added as `feat:` commits

| Commit | Change |
| --- | --- |
| `3717199` | VPC Flow Logs with CloudWatch |
| `6698909` | CloudTrail SNS notifications with a restricted topic policy |
| `c292fb5` | CloudTrail integrated with encrypted CloudWatch Logs |
| `3a3e515` | Explicit KMS key policy for S3 |
| `975712c` | Explicit KMS key policy for Secrets Manager |
| `dd8d2ee` | S3 lifecycle policy for noncurrent versions |
| `a839a15` | S3 server access logging to a dedicated bucket |

## CI and security gates

| Commit | Change |
| --- | --- |
| `40d6c72` | Terraform validation workflow (`fmt`, `init`, `validate`) |
| `a18522e` | Checkov security scanning |
| `eadeb84` | Checkov baseline: block new findings, tolerate the reviewed ones |

To reproduce this list:

```bash
git log --reverse --format='%h %ad %s' --date=short | grep -E ' (fix|security|feat|ci):'
```
