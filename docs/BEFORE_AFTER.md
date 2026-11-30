# Before and after security review

This comparison covers both the Terraform source and a short live deployment completed on 2026-11-30 in `ap-southeast-2`. Vulnerable and hardened roots were applied and checked through AWS APIs, then destroyed. Post-destroy checks found no expected lab buckets, IAM roles, CloudTrail trail, or lab VPC. Sanitized run evidence is in [`evidence/deployment/`](../evidence/deployment/).

| Control | Before (`vulnerable/`) | After (`hardened/`) | Validation evidence |
|---|---|---|---|
| Tier network | Web, app, and data SGs each permit all protocols and ports from `0.0.0.0/0` | Web accepts 80/443 from configured CIDR; app accepts 8080 from web SG; data accepts 5432 from app SG; egress narrowed to next tier | Static checks plus [`vulnerable-live-checks.json`](../evidence/deployment/vulnerable-live-checks.json) and [`hardened-live-checks.json`](../evidence/deployment/hardened-live-checks.json) |
| IAM trust | Any AWS principal can assume app role | EC2 service principal only | Static configuration plus live IAM checks in deployment evidence |
| IAM permissions | Wildcard action and resource | Bucket list plus object read scoped to the data bucket | Static configuration plus live IAM checks in deployment evidence |
| S3 public access | Public access block disabled; public object-read policy | Four public access block switches on; bucket-owner enforced ownership; no allow-public policy | Static configuration plus live S3 checks in deployment evidence |
| S3 protection | No encryption or versioning configured | SSE-KMS with the AWS-managed S3 key, versioning, and explicit deny for insecure transport | Static configuration plus live S3 checks in deployment evidence |
| Audit logging | No CloudTrail | Multi-region CloudTrail management events with log-file validation to private, encrypted audit bucket | Static configuration plus live CloudTrail checks in deployment evidence |

The captured Checkov 3.4.11 scan found 46 failed checks in the intentionally vulnerable baseline. The hardened root had 83 passes, no failed checks, and 15 documented skips. Full JSON output is in [`evidence/checkov-vulnerable.json`](../evidence/checkov-vulnerable.json) and [`evidence/checkov-hardened.json`](../evidence/checkov-hardened.json).

## Architectural note

The configuration models three subnet tiers and their security-group relationships; it does not deploy application hosts or a database. This keeps the exercise focused on security controls and avoids compute charges. The example also has no internet gateway or NAT gateway. The web ingress variable defaults to the documentation-only range `203.0.113.10/32`; replace it with a trusted source CIDR before any optional deployment.

## Residual considerations

- AWS account-level S3 Block Public Access, organization SCPs, and IAM Access Analyzer are outside the scope of this single-account example.
- S3 uses the AWS-managed KMS key; a production system may require customer-managed KMS keys and key-policy review.
- CloudTrail retention lifecycle policies are not configured here.
- Security groups are stateful; restricted egress examples are instructional and may need adaptation for DNS, patching, and application dependencies.
- A static Terraform review does not verify effective permissions, runtime exposure, region-specific behavior, or account-level guardrails.
- Checkov skips are attached to affected resources with reasons: flow logs, CloudWatch Logs forwarding, an SNS notification topic, S3 access logging, cross-region replication, event notifications, and retention lifecycle policies are omitted because they add operational scope or costs, or require organization-specific retention choices. Security-group attachment is skipped because no compute or network interfaces are deployed. CloudTrail uses the audit bucket's default AWS-managed KMS key; a customer-managed key is not created.

## Primary references

- [AWS CloudTrail S3 bucket policy guidance](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/create-s3-bucket-policy-for-cloudtrail.html) describes the scoped `GetBucketAcl` and `PutObject` permissions and recommends an `aws:SourceArn` condition used by this example.
- [Terraform AWS provider security group resource](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) documents the provider's default egress behavior and recommends standalone VPC security group rule resources for separately managed rules.
- [AWS KMS pricing](https://aws.amazon.com/kms/pricing/) notes that AWS-managed keys have no key storage charge, while API requests to those keys are billable (subject to the free tier).
