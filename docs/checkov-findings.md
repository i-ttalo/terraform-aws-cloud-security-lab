# Checkov Security Findings Review

## Scan Baseline

- Tool: Checkov 3.4.14
- Framework: Terraform
- Passed checks: 238
- Failed checks: 24
- Skipped checks: 0

## CKV2_AWS_34 — SSM Parameter Encryption

Status: Risk accepted for this lab.

The SSM parameter stores the non-sensitive environment
identifier "production".

It intentionally uses the String type.

Sensitive application credentials are managed separately
through AWS Secrets Manager.

## CKV_AWS_145 — S3 Access Logs Encryption

Status: Accepted exception due to AWS service compatibility.

The access logging destination uses SSE-S3 (AES256).

Amazon S3 Server Access Logging does not support SSE-KMS
default encryption on its destination bucket.

The bucket also uses public access blocking, a restricted
logging service principal, versioning, and lifecycle rules.

## Remaining Findings

IAM/KMS policy findings require individual justification.

Cross-region replication and additional S3 notifications
are deferred improvements.

Secrets Manager automatic rotation remains a security
improvement to evaluate.

## Deployment Validation

Static validation completed.

Runtime verification of the latest Terraform changes
has not been completed.
