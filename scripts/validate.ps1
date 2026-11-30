$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$vuln = Get-Content -Raw (Join-Path $root 'vulnerable/main.tf')
$secure = Get-Content -Raw (Join-Path $root 'hardened/main.tf')
$trail = Get-Content -Raw (Join-Path $root 'hardened/main.tf')
$checks = @(
    @{ Name = 'Vulnerable wildcard IAM action is present'; Text = $vuln; Pattern = 'Action\s*=\s*"\*"' },
    @{ Name = 'Vulnerable public S3 grant is present'; Text = $vuln; Pattern = 'Principal\s*=\s*"\*"' },
    @{ Name = 'Both roots model web, app, and data security groups'; Text = "$vuln`n$secure"; Pattern = 'aws_security_group"\s+"web"[\s\S]*aws_security_group"\s+"app"[\s\S]*aws_security_group"\s+"data"' },
    @{ Name = 'Hardened ingress does not permit all protocols'; Text = $secure; Pattern = 'protocol\s*=\s*"-1"'; Negative = $true },
    @{ Name = 'Hardened S3 public access block enables all controls'; Text = $secure; Pattern = '(?s)aws_s3_bucket_public_access_block"\s+"data"\s*\{[^}]*block_public_acls\s*=\s*true[^}]*block_public_policy\s*=\s*true[^}]*ignore_public_acls\s*=\s*true[^}]*restrict_public_buckets\s*=\s*true' },
    @{ Name = 'Hardened role trust is scoped to EC2 service'; Text = $secure; Pattern = 'Service\s*=\s*"ec2\.amazonaws\.com"' },
    @{ Name = 'Vulnerable public bucket policy waits for public access block'; Text = $vuln; Pattern = 'aws_s3_bucket_policy"\s+"public"\s*\{\s*bucket\s*=\s*aws_s3_bucket\.data\.id\s*depends_on\s*=\s*\[aws_s3_bucket_public_access_block\.data\]' },
    @{ Name = 'CloudTrail multi-region trail and log validation are enabled'; Text = $trail; Pattern = 'is_multi_region_trail\s*=\s*true[\s\S]*enable_logging\s*=\s*true[\s\S]*enable_log_file_validation\s*=\s*true' },
    @{ Name = 'CloudTrail management event selector is present'; Text = $secure; Pattern = 'include_management_events\s*=\s*true' },
    @{ Name = 'CloudTrail destination policy grants scoped delivery'; Text = $secure; Pattern = 'AllowCloudTrailWrite[\s\S]*cloudtrail\.amazonaws\.com[\s\S]*aws:SourceArn' }
)
$failed = 0
foreach ($check in $checks) {
    $matched = $check.Text -match $check.Pattern
    if ($check.Negative) { $matched = -not $matched }
    if ($matched) { Write-Output "PASS  $($check.Name)" }
    else { Write-Output "FAIL  $($check.Name)"; $failed++ }
}
if ($failed -gt 0) { throw "$failed structural check(s) failed." }
Write-Output "All $($checks.Count) structural checks passed. No AWS resources were created."
