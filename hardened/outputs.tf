output "vpc_id" {
  description = "ID of the segmented lab VPC."
  value       = aws_vpc.lab.id
}

output "cloudtrail_name" {
  description = "Multi-region management-event trail name."
  value       = aws_cloudtrail.audit.name
}

output "data_bucket_name" {
  description = "Private training data bucket name."
  value       = aws_s3_bucket.data.bucket
}
