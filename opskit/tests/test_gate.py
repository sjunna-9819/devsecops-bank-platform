import datetime as dt
import json

import pytest

from opskit import gate

TODAY = dt.date(2026, 6, 1)
POLICY = {"block_at": "HIGH", "max_waiver_days": 30, "required_tools": ["trivy"]}


def trivy(severity="CRITICAL", fixed="2.0"):
    vuln = {"VulnerabilityID": "CVE-1", "Severity": severity, "PkgName": "lib",
            "InstalledVersion": "1.0", "FixedVersion": fixed}
    return {"SchemaVersion": 2, "Results": [{"Target": "x", "Vulnerabilities": [vuln]}]}


def waiver(**over):
    return {**POLICY, "waivers": [{"id": "CVE-1", "reason": "r", "owner": "o", "ticket": "T-1",
                                   "expires": dt.date(2026, 6, 20), **over}]}


def decide(report, policy=POLICY):
    return gate.evaluate(gate.parse_trivy(report), policy, TODAY)[0]


def test_fixable_critical_blocks():
    assert not decide(trivy())


def test_medium_and_unfixable_do_not_block():
    assert decide(trivy("MEDIUM"))
    assert decide(trivy(fixed=""))


def test_valid_waiver_passes():
    assert decide(trivy(), waiver())


@pytest.mark.parametrize("bad", [
    {"expires": dt.date(2026, 5, 31)}, {"expires": dt.date(2027, 6, 1)}, {"owner": ""}, {"ticket": None},
])
def test_bad_waivers_are_ignored(bad):
    assert not decide(trivy(), waiver(**bad))


def test_secrets_cannot_be_waived():
    leak = gate.parse_gitleaks([{"RuleID": "CVE-1", "File": "a", "StartLine": 1}])
    assert not gate.evaluate(leak, waiver(), TODAY)[0]


def test_missing_or_broken_report_fails_closed(tmp_path):
    with pytest.raises(gate.GateError, match="no report from: trivy"):
        gate.load_reports(tmp_path, ["trivy"])
    (tmp_path / "trivy-x.json").write_text("{}")
    with pytest.raises(gate.GateError):
        gate.load_reports(tmp_path, ["trivy"])


def test_snyk_auth_error_is_not_a_clean_scan(tmp_path):
    (tmp_path / "snyk-x.json").write_text(json.dumps({"ok": False, "error": "auth"}))
    with pytest.raises(gate.GateError, match="auth"):
        gate.load_reports(tmp_path, ["snyk"])


def test_snyk_uses_cve_id():
    vuln = {"id": "SNYK-1", "severity": "high", "packageName": "a", "version": "1",
            "identifiers": {"CVE": ["CVE-9"]}, "fixedIn": ["2"]}
    assert gate.parse_snyk({"vulnerabilities": [vuln]})[0].id == "CVE-9"
