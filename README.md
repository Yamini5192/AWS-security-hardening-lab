# AWS Security Hardening Lab

A portfolio-ready Terraform lab showing how to identify and remediate common IAM, network, S3, and audit-logging weaknesses in a three-tier AWS design.

> **Cost and safety:** `vulnerable/` intentionally creates insecure resources and was used only for a short, monitored lab run in a disposable account. Both roots were destroyed and checked for remaining lab resources. Terraform `plan`/`apply` can create billable resources, and AWS pricing varies. The existing $5 monthly AWS budget sends alerts at 50%, 80%, and 100%; it is not a spending cap, and billing data can be delayed. This project does not promise a zero-cost cloud deployment.

## What is included
- `vulnerable/`: deliberately insecure example used for controlled, short-lived validation only; never run it in a non-disposable account.
- `hardened/`: remediated network, IAM, S3, and CloudTrail configuration. No EC2 instances, NAT gateway, load balancer, or other continuously billed compute is included.
- `docs/`: vulnerability register and before/after comparison.
- `evidence/`: architecture diagram, local validation records, and sanitized CLI/API evidence from a temporary AWS deployment and teardown. No console screenshots were captured.
- `scripts/`: offline structural checks for the expected vulnerable and hardened controls.
- `.github/workflows/`: CI runs formatting, Terraform validation, and strict Checkov scans of both roots; it never deploys.

## Vulnerability and remediation summary

| Area | Deliberately vulnerable example | Hardened configuration |
|---|---|---|
| Network | Web, app, and data tiers each allow public ingress on every port and unrestricted egress | Web ingress limited to HTTP/HTTPS from an explicit CIDR; app and data ingress restricted to upstream security groups; restricted egress |
| IAM | `Action = "*"`, `Resource = "*"`; broad EC2 trust | Explicit trust principal and only S3 object read/list permissions scoped to the lab bucket |
| S3 | Public access block disabled and public-read bucket policy | All public access block settings enabled; bucket-owner enforced ownership; versioning; SSE-KMS with the AWS-managed S3 key; TLS-only bucket policy |
| Logging | No audit trail | Multi-region CloudTrail management events delivered to a private, encrypted, TLS-only S3 bucket |

Read [the before-and-after report](docs/BEFORE_AFTER.md) and [the vulnerability register](docs/VULNERABILITY_REGISTER.md) for details and limitations.

## Free local workflow

1. Install Terraform and optionally Checkov (both have free local use options).
2. Run the offline checks from the repository root:

   ```powershell
   ./scripts/validate.ps1
   ```

3. If Terraform is installed, format and validate each root:

   ```powershell
   terraform -chdir=vulnerable init -backend=false
   terraform -chdir=vulnerable validate
   terraform -chdir=hardened init -backend=false
   terraform -chdir=hardened validate
   ```

`init` may download provider plugins; `-backend=false` prevents remote-state setup. Terraform `validate` checks configuration syntax and internal consistency, not AWS behavior. CI uses a no-credentials validation path and does not run `apply`.

To reproduce scanner evidence, install Checkov and run:

```powershell
python -m pip install -r scripts/requirements-checkov.txt
python scripts/checkov_report.py
```

The report generator expects Checkov to find issues in the deliberately vulnerable baseline and to return a clean scan for the hardened root. It exits nonzero when either expectation is not met. Review findings in context; scanner results are not a certification or guarantee of security.

## Temporary AWS deployment evidence

On 2026-11-30, both roots were applied in account `3407********` in `ap-southeast-2`, live controls were checked, and each root was destroyed. The vulnerable run verified the intentionally open tier security groups, wildcard IAM access and trust, and public bucket behavior. The hardened run verified restricted ingress, scoped IAM, private encrypted and versioned buckets, and multi-region CloudTrail with log-file validation. AWS API checks after each teardown found no expected lab buckets, roles, trail, or VPC. See [deployment evidence](evidence/deployment/). The run used an existing $5/month budget alert; alerts are not a cap and charges may still occur. No application hosts or database were deployed.

## GitHub repository

This folder is a Git-ready repository. To publish it in your own GitHub account for free, create an empty repository on GitHub, then run:

```powershell
git init -b main
git add .
git commit -m "Add AWS security hardening lab"
git remote add origin https://github.com/<YOUR-USER>/aws-security-hardening-lab.git
git push -u origin main
```

GitHub Free supports public repositories. Replace `<YOUR-USER>` with your GitHub username. Do not commit credentials, Terraform state, or `.tfvars` files containing secrets.

## Learning objectives

- Explain least privilege and trust policies in IAM.
- Apply tier-to-tier network segmentation with security-group references.
- Block public S3 access and require encryption in transit and at rest.
- Enable centralized, multi-region management-event auditing.
- Validate Terraform statically and compare live controls in a short-lived, disposable deployment.

## Disclaimer

This is an educational example, not a production reference architecture. Adapt account-level controls, threat model, retention, key management, and operational monitoring to your organization.
