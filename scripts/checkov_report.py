"""Run Checkov against both lab roots, preserving raw JSON output and enforcing expectations."""

from __future__ import annotations

import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / "evidence"
CHECKOV_RUNNER = (
    "from checkov.main import Checkov; import sys; "
    "raise SystemExit(Checkov().run())"
)


def failed_checks(payload: object) -> int:
    if isinstance(payload, list):
        return sum(failed_checks(item) for item in payload)
    if isinstance(payload, dict):
        summary = payload.get("summary")
        if isinstance(summary, dict) and isinstance(summary.get("failed"), int):
            return summary["failed"]
        results = payload.get("results")
        if isinstance(results, dict):
            failed = results.get("failed_checks")
            if isinstance(failed, list):
                return len(failed)
        return 0
    return 0


def parsing_errors(payload: object) -> int:
    if isinstance(payload, list):
        return sum(parsing_errors(item) for item in payload)
    if isinstance(payload, dict):
        summary = payload.get("summary")
        if isinstance(summary, dict) and isinstance(summary.get("parsing_errors"), int):
            return summary["parsing_errors"]
        results = payload.get("results")
        if isinstance(results, dict) and isinstance(results.get("parsing_errors"), list):
            return len(results["parsing_errors"])
    return 0


def main() -> int:
    version_run = subprocess.run(
        [sys.executable, "-c", CHECKOV_RUNNER, "--version"],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    if version_run.returncode != 0:
        print(version_run.stderr or version_run.stdout, file=sys.stderr)
        return version_run.returncode
    version = version_run.stdout.strip()
    timestamp = datetime.now(timezone.utc).isoformat()
    all_ok = True

    for name, expected in (("vulnerable", "findings"), ("hardened", "clean")):
        command = [
            sys.executable,
            "-c",
            CHECKOV_RUNNER,
            "-d",
            str(ROOT / name),
            "--framework",
            "terraform",
            "--output",
            "json",
        ]
        scan = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, check=False)
        try:
            raw_json = json.loads(scan.stdout)
        except json.JSONDecodeError as exc:
            report = {
                "tool": "Checkov",
                "version": version,
                "target": name,
                "scanned_at_utc": timestamp,
                "command": command,
                "exit_code": scan.returncode,
                "stdout": scan.stdout,
                "stderr": scan.stderr,
                "json_parse_error": str(exc),
            }
            (EVIDENCE / f"checkov-{name}.json").write_text(
                json.dumps(report, indent=2) + "\n", encoding="utf-8"
            )
            print(f"FAIL {name}: Checkov did not return valid JSON.", file=sys.stderr)
            return 2

        failures = failed_checks(raw_json)
        parser_errors = parsing_errors(raw_json)
        if expected == "findings":
            expected_ok = failures > 0 and scan.returncode != 0 and parser_errors == 0
        else:
            expected_ok = failures == 0 and scan.returncode == 0 and parser_errors == 0
        report = {
            "tool": "Checkov",
            "version": version,
            "target": name,
            "scanned_at_utc": timestamp,
            "command": command,
            "exit_code": scan.returncode,
            "failed_check_count": failures,
            "parsing_error_count": parser_errors,
            "expectation": f"{expected} (intentional baseline)" if expected == "findings" else expected,
            "expectation_met": expected_ok,
            "scanner_output": raw_json,
            "stderr": scan.stderr,
        }
        (EVIDENCE / f"checkov-{name}.json").write_text(
            json.dumps(report, indent=2) + "\n", encoding="utf-8"
        )
        status = "PASS" if expected_ok else "FAIL"
        print(f"{status} {name}: {failures} failed checks; Checkov exit {scan.returncode}.")
        all_ok = all_ok and expected_ok

    return 0 if all_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
