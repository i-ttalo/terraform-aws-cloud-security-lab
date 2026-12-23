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

## Cost-Optimized Profile: Accepted Checkov Findings

The following findings are explicitly accepted for the
cost-optimized laboratory profile. They are not considered
remediated and must be reassessed before production use.

### CKV_AWS_338 - CloudWatch Log Retention

Affected resources:
- aws_cloudwatch_log_group.cloudtrail
- aws_cloudwatch_log_group.flow_log_group

The default profile retains logs for 14 days to limit
storage costs. The advanced security configuration
supports 365-day retention when the corresponding
custom KMS options are enabled.

The default profile does not satisfy a one-year
log-retention requirement.

### CKV_AWS_145 - S3 KMS Encryption

Affected resources:
- aws_s3_bucket.cloudtrail_logs
- aws_s3_bucket.app_files

Both buckets use SSE-S3 (AES256) by default.
SSE-KMS can be enabled using their respective
custom KMS variables.

SSE-S3 provides server-side encryption at rest,
but does not satisfy requirements for customer-managed
KMS encryption keys.

### Scope and Risk Acceptance

These exceptions apply only to this temporary,
cost-optimized AWS security laboratory.

They do not represent general production exemptions.
Production deployments require a separate assessment
of encryption, retention, compliance, and costs.

The Checkov baseline records these specific accepted
findings. New findings continue to be evaluated by CI.
