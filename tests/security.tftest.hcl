mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:iam::123456789012:root"
      user_id    = "AIDAEXAMPLE"
    }
  }

  mock_data "aws_region" {
    defaults = {
      name   = "sa-east-1"
      region = "sa-east-1"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_data "aws_ami" {
    defaults = {
      id = "ami-0123456789abcdef0"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "ami-0123456789abcdef0"
    }
  }

  mock_resource "aws_sns_topic" {
    defaults = {
      arn = "arn:aws:sns:sa-east-1:123456789012:mock-topic"
    }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:sa-east-1:123456789012:log-group:/mock/log-group"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  mock_resource "aws_iam_instance_profile" {
    defaults = {
      arn = "arn:aws:iam::123456789012:instance-profile/mock-profile"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      arn    = "arn:aws:kms:sa-east-1:123456789012:key/11111111-2222-3333-4444-555555555555"
      key_id = "11111111-2222-3333-4444-555555555555"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::mock-bucket"
    }
  }
}


run "ec2_and_network_hardening" {
  command = apply

  variables {
    enable_ec2 = true
  }

  assert {
    condition     = aws_instance.web[0].metadata_options[0].http_tokens == "required"
    error_message = "EC2 must enforce IMDSv2."
  }

  assert {
    condition     = aws_instance.web[0].root_block_device[0].encrypted == true
    error_message = "EC2 root volume must be encrypted."
  }

  assert {
    condition     = aws_subnet.private-subnet.map_public_ip_on_launch != true
    error_message = "Private subnet must not assign public IPs."
  }

  assert {
    condition     = aws_subnet.public_subnet.map_public_ip_on_launch == false
    error_message = "Public subnet must not auto-assign public IPs."
  }
}

run "audit_and_logging" {
  command = apply

  variables {
    enable_cloudtrail_custom_kms      = true
    enable_cloudtrail_logs_custom_kms = true
    enable_flow_logs_custom_kms       = true
  }

  assert {
    condition     = aws_cloudtrail.main.is_multi_region_trail == true
    error_message = "CloudTrail must be multi-region."
  }
  assert {
    condition     = aws_cloudtrail.main.enable_log_file_validation == true
    error_message = "CloudTrail log file validation must be enabled."
  }
  assert {
    condition     = aws_cloudtrail.main.kms_key_id != null
    error_message = "CloudTrail must be encrypted with a KMS key."
  }
  assert {
    condition     = aws_flow_log.vpc_flow_log.traffic_type == "ALL"
    error_message = "VPC Flow Logs must capture ALL traffic."
  }
  assert {
    condition     = aws_cloudwatch_log_group.flow_log_group.retention_in_days == 365
    error_message = "Flow log retention must be 365 days."
  }
  assert {
    condition     = aws_cloudwatch_log_group.flow_log_group.kms_key_id != null && aws_cloudwatch_log_group.cloudtrail.kms_key_id != null
    error_message = "CloudWatch log groups must be KMS-encrypted."
  }
}

run "encryption" {
  command = apply

  variables {
    enable_cloudtrail_custom_kms      = true
    enable_cloudtrail_sns_custom_kms  = true
    enable_cloudtrail_logs_custom_kms = true
    enable_flow_logs_custom_kms       = true
    enable_s3_custom_kms              = true
    enable_secrets_custom_kms         = true
  }

  assert {
    condition = alltrue([
      for k in concat(
        aws_kms_key.cloudtrail,
        aws_kms_key.cloudtrail_sns,
        aws_kms_key.cloudtrail_logs,
        aws_kms_key.flow_logs,
        aws_kms_key.s3,
        aws_kms_key.secrets
      ) : k.enable_key_rotation
    ])
    error_message = "All 6 KMS keys must have rotation enabled."
  }
  assert {
    condition     = aws_sns_topic.cloudtrail_notifications.kms_master_key_id != null
    error_message = "CloudTrail SNS topic must be encrypted."
  }
  assert {
    condition     = aws_secretsmanager_secret.database.kms_key_id != null
    error_message = "Secrets Manager secret must use a customer-managed KMS key."
  }
}

run "s3_protection" {
  command = apply

  variables {
    enable_s3_custom_kms         = true
    enable_cloudtrail_custom_kms = true
  }

  assert {
    condition = alltrue([
      for p in [
        aws_s3_bucket_public_access_block.app_files,
        aws_s3_bucket_public_access_block.cloudtrail_logs,
        aws_s3_bucket_public_access_block.access_logs
      ] : p.block_public_acls && p.block_public_policy && p.ignore_public_acls && p.restrict_public_buckets
    ])
    error_message = "All buckets must block public access."
  }
  assert {
    condition = alltrue([
      for v in [
        aws_s3_bucket_versioning.app_files,
        aws_s3_bucket_versioning.cloudtrail_logs,
        aws_s3_bucket_versioning.access_logs_versioning
      ] : contains([for c in v.versioning_configuration : c.status], "Enabled")
    ])
    error_message = "All buckets must have versioning enabled."
  }
  assert {
    condition = contains(flatten([
      for r in aws_s3_bucket_server_side_encryption_configuration.app_files.rule :
      [for d in r.apply_server_side_encryption_by_default : d.sse_algorithm]
    ]), "aws:kms")
    error_message = "App bucket must use SSE-KMS."
  }
  assert {
    condition = contains(flatten([
      for r in aws_s3_bucket_server_side_encryption_configuration.cloudtrail_logs.rule :
      [for d in r.apply_server_side_encryption_by_default : d.sse_algorithm]
    ]), "aws:kms")
    error_message = "CloudTrail bucket must use SSE-KMS."
  }
  assert {
    condition     = aws_s3_bucket_logging.app_files.target_bucket == aws_s3_bucket.access_logs.id && aws_s3_bucket_logging.cloudtrail_logs.target_bucket == aws_s3_bucket.access_logs.id
    error_message = "App and CloudTrail buckets must send access logs to the access-log bucket."
  }
}

run "ec2_iam_no_wildcard_resources" {
  command = apply

  assert {
    condition = alltrue([
      for p in [
        aws_iam_role_policy.ec2_s3_read,
        aws_iam_role_policy.ec2_parameter_read,
        aws_iam_role_policy.ec2_secrets_read
      ] : !strcontains(p.policy, "\"Resource\":\"*\"") && !strcontains(p.policy, "\"Resource\":[\"*\"]")
    ])
    error_message = "EC2 policies must not use Resource: *."
  }
}