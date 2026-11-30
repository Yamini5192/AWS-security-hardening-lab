# INTENTIONALLY INSECURE TRAINING EXAMPLE. Never apply in a real or shared account.
resource "aws_vpc" "lab" {
  cidr_block           = "10.40.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = var.lab_name }
}

resource "aws_subnet" "web" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.40.1.0/24"
  map_public_ip_on_launch = true
  tags                    = { Name = "${var.lab_name}-web" }
}

resource "aws_subnet" "app" {
  vpc_id     = aws_vpc.lab.id
  cidr_block = "10.40.2.0/24"
  tags       = { Name = "${var.lab_name}-app" }
}

resource "aws_subnet" "data" {
  vpc_id     = aws_vpc.lab.id
  cidr_block = "10.40.3.0/24"
  tags       = { Name = "${var.lab_name}-data" }
}

resource "aws_security_group" "web" {
  name   = "${var.lab_name}-web-open"
  vpc_id = aws_vpc.lab.id
  ingress {
    description = "INTENTIONALLY OPEN: every protocol and port from the internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "app" {
  name   = "${var.lab_name}-app-open"
  vpc_id = aws_vpc.lab.id
  ingress {
    description = "INTENTIONALLY OPEN: every protocol and port from the internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "data" {
  name   = "${var.lab_name}-data-open"
  vpc_id = aws_vpc.lab.id
  ingress {
    description = "INTENTIONALLY OPEN: every protocol and port from the internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_role" "app" {
  name = "${var.lab_name}-admin-like"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = { AWS = "*" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "app" {
  name = "${var.lab_name}-wildcard"
  role = aws_iam_role.app.id
  policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Action = "*", Resource = "*" }]
  })
}

resource "aws_s3_bucket" "data" {
  bucket        = "${var.lab_name}-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket_public_access_block" "data" {
  bucket                  = aws_s3_bucket.data.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "public" {
  bucket     = aws_s3_bucket.data.id
  depends_on = [aws_s3_bucket_public_access_block.data]
  policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = "*", Action = "s3:GetObject", Resource = "${aws_s3_bucket.data.arn}/*" }]
  })
}

# No CloudTrail resource is defined: management activity is not recorded by this lab.
