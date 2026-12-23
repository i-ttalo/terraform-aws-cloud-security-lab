resource "aws_s3_bucket" "app_files" {
  bucket = "${var.project_prefix}-app-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name = "cloud-security-lab-files"
  }
}

resource "aws_s3_bucket_public_access_block" "app_files" {
  bucket = aws_s3_bucket.app_files.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_kms_key" "s3" {
  count = var.enable_s3_custom_kms ? 1 : 0

  description             = "KMS key for cloud security lab S3 bucket"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name = "cloud-security-lab-s3-key"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_files" {
  bucket = aws_s3_bucket.app_files.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = var.enable_s3_custom_kms ? "aws:kms" : "AES256"

      kms_master_key_id = var.enable_s3_custom_kms ? aws_kms_key.s3[0].arn : null
    }
  }

  depends_on = [
    aws_kms_key_policy.s3
  ]
}

resource "aws_s3_bucket_versioning" "app_files" {
  bucket = aws_s3_bucket.app_files.id

  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_iam_policy_document" "s3_kms" {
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
}

resource "aws_kms_key_policy" "s3" {
  count = var.enable_s3_custom_kms ? 1 : 0

  key_id = aws_kms_key.s3[0].id
  policy = data.aws_iam_policy_document.s3_kms.json
}

resource "aws_s3_bucket_lifecycle_configuration" "app_files" {
  bucket = aws_s3_bucket.app_files.id

  rule {
    id     = "expire-old-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.app_files]
}
