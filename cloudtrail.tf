locals {
  cloudtrail_trail_arn = "arn:aws:cloudtrail:${var.aws_region}:${data.aws_caller_identity.current.account_id}:trail/cloud-security-lab-trail"
}

resource "aws_s3_bucket" "cloudtrail_logs" {
  bucket = "${var.project_prefix}-cloudtrail-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "cloud-security-lab-cloudtrail-logs"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  depends_on = [aws_s3_bucket_versioning.cloudtrail_logs]

  rule {
    id     = "cloudtrail-logs-lifecycle"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 365
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_kms_key" "cloudtrail" {
  description             = "KMS key for CloudTrail audit logs encryption"
  count                   = var.enable_cloudtrail_custom_kms ? 1 : 0
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "EnableRootPermissions"
        Effect = "Allow"

        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }

        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowCloudTrailEncryption"
        Effect = "Allow"

        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }

        Action   = "kms:GenerateDataKey*"
        Resource = "*"

        Condition = {
          StringLike = {
            "kms:EncryptionContext:aws:cloudtrail:arn" = "arn:aws:cloudtrail:*:${data.aws_caller_identity.current.account_id}:trail/*"
          }
        }
      }
    ]
  })

  tags = {
    Name = "cloud-security-lab-cloudtrail-key"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = var.enable_cloudtrail_custom_kms ? "aws:kms" : "AES256"

      kms_master_key_id = var.enable_cloudtrail_custom_kms ? aws_kms_key.cloudtrail[0].arn : null
    }
  }
}

resource "aws_s3_bucket_policy" "cloudtrail_logs" {
  bucket = aws_s3_bucket.cloudtrail_logs.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "CloudTrailAclCheck"
        Effect = "Allow"

        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }

        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.cloudtrail_logs.arn

        Condition = {
          StringEquals = {
            "aws:SourceArn" = local.cloudtrail_trail_arn
          }
        }
      },
      {
        Sid    = "CloudTrailWrite"
        Effect = "Allow"

        Principal = {
          Service = "cloudtrail.amazonaws.com"
        }

        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.cloudtrail_logs.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"

        Condition = {
          StringEquals = {
            "aws:SourceArn" = local.cloudtrail_trail_arn
            "s3:x-amz-acl"  = "bucket-owner-full-control"
          }
        }
      }
    ]
  })
}


resource "aws_cloudtrail" "main" {
  name                       = "cloud-security-lab-trail"
  s3_bucket_name             = aws_s3_bucket.cloudtrail_logs.id
  kms_key_id                 = var.enable_cloudtrail_custom_kms ? aws_kms_key.cloudtrail[0].arn : null
  cloud_watch_logs_group_arn = var.enable_cloudtrail_cloudwatch_delivery ? aws_cloudwatch_log_group.cloudtrail.arn : null

  cloud_watch_logs_role_arn  = var.enable_cloudtrail_cloudwatch_delivery ? aws_iam_role.cloudtrail_cloudwatch.arn : null
  enable_log_file_validation = true
  sns_topic_name             = aws_sns_topic.cloudtrail_notifications.name
  is_multi_region_trail      = true

  depends_on = [
    aws_s3_bucket_policy.cloudtrail_logs,
    aws_s3_bucket_server_side_encryption_configuration.cloudtrail_logs,
    aws_sns_topic_policy.cloudtrail_notifications,
    aws_iam_role_policy.cloudtrail_cloudwatch
  ]
}

resource "aws_sns_topic" "cloudtrail_notifications" {
  name = "cloud-security-lab-cloudtrail-notifications"

  kms_master_key_id = var.enable_cloudtrail_sns_custom_kms ? aws_kms_key.cloudtrail_sns[0].arn : null

  tags = {
    Name = "cloudtrail-notifications"
  }
}

data "aws_iam_policy_document" "cloudtrail_sns" {
  statement {
    sid    = "AllowCloudTrailPublish"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    actions = ["sns:Publish"]

    resources = [
      aws_sns_topic.cloudtrail_notifications.arn
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [local.cloudtrail_trail_arn]
    }
  }
}

resource "aws_sns_topic_policy" "cloudtrail_notifications" {
  arn    = aws_sns_topic.cloudtrail_notifications.arn
  policy = data.aws_iam_policy_document.cloudtrail_sns.json
}

resource "aws_kms_key" "cloudtrail_sns" {
  description             = "KMS key for CloudTrail SNS notifications"
  count                   = var.enable_cloudtrail_sns_custom_kms ? 1 : 0
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy                  = data.aws_iam_policy_document.cloudtrail_sns_kms.json

  tags = {
    Name = "cloudtrail-sns-kms"
  }
}

data "aws_iam_policy_document" "cloudtrail_sns_kms" {
  statement {
    sid    = "EnableAccountKeyManagement"
    effect = "Allow"

    principals {
      type = "AWS"
      identifiers = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      ]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "AllowCloudTrailEncryption"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    actions = [
      "kms:GenerateDataKey*",
      "kms:Decrypt"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}