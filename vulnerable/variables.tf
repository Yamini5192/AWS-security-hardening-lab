variable "aws_region" {
  description = "AWS region used only if this intentionally vulnerable example is deployed (not recommended)."
  type        = string
  default     = "us-east-1"
}

variable "lab_name" {
  description = "Name prefix for lab resources."
  type        = string
  default     = "insecure-hardening-lab"
}
