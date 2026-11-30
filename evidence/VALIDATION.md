# Validation evidence

## Evidence status

- **Local structural check:** passed all 10 assertions on 2026-11-30 with `./scripts/validate.ps1`; it checks vulnerable findings, matching tier groups, the bucket-policy dependency, S3 protections, scoped IAM trust, and CloudTrail controls.
- **Checkov 3.4.11 baseline scan:** 46 failed checks, exit code 1, as expected for the intentionally vulnerable root. Full captured output: [`checkov-vulnerable.json`](checkov-vulnerable.json).
- **Checkov 3.4.11 hardened scan:** 83 passed, 0 failed, 15 explicitly skipped, 0 parsing errors; exit code 0. Full captured output: [`checkov-hardened.json`](checkov-hardened.json). Each skip has a source comment and reason; see the residual considerations in the before/after report.
- **Terraform 1.9.8:** `fmt -check -recursive` passed for both roots; `init -backend=false -input=false` succeeded for both; `validate -no-color` returned `Success! The configuration is valid.` for both. The AWS provider was installed locally for validation only.
- **CI gate:** Checkov runs without soft-fail. The workflow asserts that the baseline has findings and the hardened root has none, then uploads both JSON reports as an artifact.
- **AWS deployment:** On 2026-11-30, vulnerable and hardened roots were each planned and applied in `ap-southeast-2`, with live API validation; both were then destroyed. See [`deployment/`](deployment/) for sanitized plan/apply/destroy logs, control checks, and post-destroy absence checks. The account had an existing $5 monthly budget with alerts at 50%, 80%, and 100%; it is not a spending cap and billing data may lag.
- **Screenshots:** no console screenshots were captured. `architecture.svg` is a source architecture illustration. The deployment evidence consists of sanitized Terraform CLI logs and AWS API verification JSON.

## Reproduce

From the repository root:

```powershell
./scripts/validate.ps1
terraform -chdir=hardened init -backend=false
terraform -chdir=hardened validate
```

Terraform `init` may download the AWS provider. It does not create AWS infrastructure. Do not apply `vulnerable/`.
