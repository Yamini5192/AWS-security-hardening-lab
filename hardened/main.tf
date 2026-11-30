data "aws_caller_identity" "current" {}

resource "aws_vpc" "lab" {
  #checkov:skip=CKV2_AWS_11: VPC flow logs can create recurring log-ingestion and storage charges, so they are excluded from the zero-deployment-cost default path.
  cidr_block           = "10.50.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = { Name = var.lab_name }
}

resource "aws_default_security_group" "lab" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "${var.lab_name}-default-deny" }
}

# Three isolated logical tiers. No instances, internet gateway, or NAT gateway are deployed.
resource "aws_subnet" "web" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.50.1.0/24"
  map_public_ip_on_launch = false
  tags = {
    Name = "${var.lab_name}-web"
    Tier = "web"
  }
}

resource "aws_subnet" "app" {
  vpc_id     = aws_vpc.lab.id
  cidr_block = "10.50.2.0/24"
  tags = {
    Name = "${var.lab_name}-app"
    Tier = "app"
  }
}

resource "aws_subnet" "data" {
  vpc_id     = aws_vpc.lab.id
  cidr_block = "10.50.3.0/24"
  tags = {
    Name = "${var.lab_name}-data"
    Tier = "data"
  }
}

resource "aws_security_group" "web" {
  #checkov:skip=CKV2_AWS_5: No billable compute or network interfaces are deployed in this configuration.
  name        = "${var.lab_name}-web"
  description = "HTTP/S only from the configured source CIDR"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "${var.lab_name}-web" }
}

resource "aws_security_group" "app" {
  #checkov:skip=CKV2_AWS_5: No billable compute or network interfaces are deployed in this configuration.
  name        = "${var.lab_name}-app"
  description = "Application traffic only from web tier"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "${var.lab_name}-app" }
}

resource "aws_security_group" "data" {
  #checkov:skip=CKV2_AWS_5: No billable compute or network interfaces are deployed in this configuration.
  name        = "${var.lab_name}-data"
  description = "Database traffic only from app tier"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "${var.lab_name}-data" }
}

resource "aws_vpc_security_group_ingress_rule" "web_https" {
  security_group_id = aws_security_group.web.id
  description       = "HTTPS from approved source"
  cidr_ipv4         = var.allowed_web_cidr
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP from approved source (redirect to HTTPS at application layer)"
  cidr_ipv4         = var.allowed_web_cidr
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "web_to_app" {
  security_group_id            = aws_security_group.web.id
  description                  = "Web tier to app tier only"
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "app_from_web" {
  security_group_id            = aws_security_group.app.id
  description                  = "Application requests from web tier"
  referenced_security_group_id = aws_security_group.web.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_to_data" {
  security_group_id            = aws_security_group.app.id
  description                  = "Database traffic only to data tier"
  referenced_security_group_id = aws_security_group.data.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "data_from_app" {
  security_group_id            = aws_security_group.data.id
  description                  = "PostgreSQL from app tier"
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_iam_role" "app" {
  name = "${var.lab_name}-app-readonly"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect    = "Allow",
      Principal = { Service = "ec2.amazonaws.com" },
      Action    = "sts:AssumeRole"
    }]
  })
  tags = { Name = "${var.lab_name}-app-role" }
}

resource "aws_iam_role_policy" "app" {
  name = "${var.lab_name}-object-read"
  role = aws_iam_role.app.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      { Effect = "Allow", Action = ["s3:ListBucket"], Resource = aws_s3_bucket.data.arn },
      { Effect = "Allow", Action = ["s3:GetObject"], Resource = "${aws_s3_bucket.data.arn}/*" }
    ]
  })
}

resource "aws_s3_bucket" "data" {
  #checkov:skip=CKV_AWS_18: Server access logging requires a separate destination bucket and adds storage/requests outside this cost-minimized lab.
  #checkov:skip=CKV_AWS_144: Cross-region replication requires a second bucket and ongoing replicated storage/requests.
  #checkov:skip=CKV2_AWS_61: Data retention is intentionally left to the lab owner rather than imposing an arbitrary expiration period.
  #checkov:skip=CKV2_AWS_62: Event notifications need a consumer and are outside this infrastructure-only lab.
  bucket        = "${var.lab_name}-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  force_destroy = false
  tags = {
    Name               = "${var.lab_name}-data"
    DataClassification = "training"
  }
}

resource "aws_s3_bucket_ownership_controls" "data" {
  bucket = aws_s3_bucket.data.id
  rule { object_ownership = "BucketOwnerEnforced" }
}

resource "aws_s3_bucket_public_access_block" "data" {
  bucket                  = aws_s3_bucket.data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "data" {
  bucket = aws_s3_bucket.data.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "data" {
  bucket = aws_s3_bucket.data.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "aws:kms" }
  }
}

resource "aws_s3_bucket_policy" "data" {
  bucket = aws_s3_bucket.data.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Sid       = "DenyInsecureTransport",
      Effect    = "Deny",
      Principal = "*",
      Action    = "s3:*",
      Resource  = [aws_s3_bucket.data.arn, "${aws_s3_bucket.data.arn}/*"],
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}

resource "aws_s3_bucket" "audit" {
  # Empty generated CloudTrail objects during the explicitly requested lab teardown.
  #checkov:skip=CKV_AWS_18: A separate access-log destination is outside this cost-minimized lab.
  #checkov:skip=CKV_AWS_144: Cross-region replication requires a second bucket and ongoing replicated storage/requests.
  #checkov:skip=CKV2_AWS_61: Audit retention must be selected for the organization's legal and operational requirements.
  #checkov:skip=CKV2_AWS_62: Event notifications need a consumer and are outside this infrastructure-only lab.
  bucket        = "${var.lab_name}-audit-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  force_destroy = true
  tags = {
    Name               = "${var.lab_name}-audit"
    DataClassification = "audit"
  }
}

resource "aws_s3_bucket_ownership_controls" "audit" {
  bucket = aws_s3_bucket.audit.id
  rule { object_ownership = "BucketOwnerEnforced" }
}

resource "aws_s3_bucket_public_access_block" "audit" {
  bucket                  = aws_s3_bucket.audit.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "audit" {
  bucket = aws_s3_bucket.audit.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "aws:kms" }
  }
}

resource "aws_s3_bucket_versioning" "audit" {
  bucket = aws_s3_bucket.audit.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_policy" "audit" {
  bucket = aws_s3_bucket.audit.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowCloudTrailBucketAclCheck",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "s3:GetBucketAcl",
        Resource  = aws_s3_bucket.audit.arn,
        Condition = { StringEquals = { "aws:SourceArn" = "arn:aws:cloudtrail:${var.aws_region}:${data.aws_caller_identity.current.account_id}:trail/${var.lab_name}-management-events" } }
      },
      {
        Sid       = "AllowCloudTrailWrite",
        Effect    = "Allow",
        Principal = { Service = "cloudtrail.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.audit.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*",
        Condition = { StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control", "aws:SourceArn" = "arn:aws:cloudtrail:${var.aws_region}:${data.aws_caller_identity.current.account_id}:trail/${var.lab_name}-management-events" } }
      },
      {
        Sid       = "DenyInsecureTransport",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource  = [aws_s3_bucket.audit.arn, "${aws_s3_bucket.audit.arn}/*"],
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      }
    ]
  })
}

resource "aws_cloudtrail" "audit" {
  #checkov:skip=CKV_AWS_252: SNS notifications are optional and would require a consumer/notification workflow.
  #checkov:skip=CKV_AWS_35: The log bucket enforces SSE-KMS with the AWS-managed S3 key; a customer-managed key adds configuration and cost beyond this lab.
  #checkov:skip=CKV2_AWS_10: CloudWatch Logs ingestion and retention are optional and can add recurring cost; the trail delivers to the protected S3 bucket.
  name                          = "${var.lab_name}-management-events"
  s3_bucket_name                = aws_s3_bucket.audit.id
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_logging                = true
  enable_log_file_validation    = true
  depends_on                    = [aws_s3_bucket_policy.audit]
  event_selector {
    read_write_type           = "All"
    include_management_events = true
  }
  tags = { Name = "${var.lab_name}-cloudtrail" }
}
