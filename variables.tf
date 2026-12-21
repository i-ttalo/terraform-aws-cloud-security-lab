variable "aws_region" {
  description = "AWS region where resources will be created"
  type        = string
  default     = "sa-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block used by the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidr" {
  description = "CIDR block used by the private subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "project_prefix" {
  description = "Prefix for globally unique AWS resource names"
  type        = string
  default     = "cloud-security-lab"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.project_prefix))
    error_message = "Use 3 to 24 lowercase letters, numbers or hyphens."
  }
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for outbound internet access from private subnets"
  type        = bool
  default     = false
}

variable "enable_ec2" {
  description = "Enable the private EC2 instance for lab testing"
  type        = bool
  default     = false
}

variable "enable_flow_logs_custom_kms" {
  description = "Use a customer-managed KMS key for VPC Flow Logs"
  type        = bool
  default     = false
}

variable "enable_secrets_custom_kms" {
  description = "Use a customer-managed KMS key for Secrets Manager"
  type        = bool
  default     = false
}

variable "enable_s3_custom_kms" {
  description = "Use a customer-managed KMS key for application S3 bucket"
  type        = bool
  default     = false
}

variable "enable_cloudtrail_logs_custom_kms" {
  description = "Use a customer-managed KMS key for CloudTrail CloudWatch Logs"
  type        = bool
  default     = false
}

variable "enable_cloudtrail_custom_kms" {
  description = "Use a customer-managed KMS key for CloudTrail S3 logs"
  type        = bool
  default     = false
}

variable "enable_cloudtrail_sns_custom_kms" {
  description = "Use a customer-managed KMS key for CloudTrail SNS notifications"
  type        = bool
  default     = false
}

variable "enable_cloudtrail_cloudwatch_delivery" {
  description = "Enable CloudTrail delivery to CloudWatch Logs"
  type        = bool
  default     = false
}