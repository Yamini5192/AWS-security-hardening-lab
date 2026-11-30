variable "aws_region" {
  description = "AWS region for the optional hardened deployment."
  type        = string
  default     = "us-east-1"
}

variable "lab_name" {
  description = "Lowercase prefix (3-20 characters) for globally unique bucket names."
  type        = string
  default     = "secure-hardening-lab"
  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.lab_name))
    error_message = "lab_name must be 3-20 lowercase letters, digits, or hyphens."
  }
}

variable "allowed_web_cidr" {
  description = "CIDR allowed to reach the demo web tier. Set to your public IP /32 before an optional deployment."
  type        = string
  default     = "203.0.113.10/32"
}
