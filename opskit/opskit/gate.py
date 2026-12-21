"""One release decision from many scanners.

Each scanner has its own JSON shape. We normalise them into Finding, then apply one
policy: block fixable findings at or above a severity unless a valid waiver exists.
"""

from __future__ import annotations

import datetime as dt
import json
from dataclasses import dataclass
from pathlib import Path

SEVERITIES = ["UNKNOWN", "LOW", "MEDIUM", "HIGH", "CRITICAL"]


class GateError(Exception):
    """The gate cannot make a decision. Callers must treat this as a failure."""


@dataclass(frozen=True)
class Finding:
    tool: str
    id: str
    severity: str
    where: str
    fix: str | None  # None means no fix exists yet


def parse_trivy(data: dict) -> list[Finding]:
    if "SchemaVersion" not in data:
        raise GateError("not a Trivy report")
    found = []
    for result in data.get("Results") or []:
        for v in result.get("Vulnerabilities") or []:
            found.append(Finding(
                "trivy", v["VulnerabilityID"], v.get("Severity", "UNKNOWN"),
                f'{v["PkgName"]} {v["InstalledVersion"]}', v.get("FixedVersion") or None))
        for m in result.get("Misconfigurations") or []:
            found.append(Finding("trivy-config", m["ID"], m.get("Severity", "UNKNOWN"),
                                 result["Target"], m.get("Resolution") or "change the configuration"))
    return found


def parse_snyk(data: dict | list) -> list[Finding]:
    found = []
    for project in data if isinstance(data, list) else [data]:
        if "vulnerabilities" not in project:
            raise GateError(f'Snyk did not complete: {project.get("error", "no vulnerabilities key")}')
        for v in project["vulnerabilities"]:
            # Snyk IDs differ from CVEs; prefer the CVE so one waiver covers both tools.
            cves = v.get("identifiers", {}).get("CVE") or []
            fixed = ", ".join(v.get("fixedIn") or [])
            if v.get("nearestFixedInVersion"):
                fixed = v["nearestFixedInVersion"]
            found.append(Finding("snyk", cves[0] if cves else v["id"], v["severity"].upper(),
                                 f'{v["packageName"]} {v["version"]}', fixed or None))
    return found


def parse_gitleaks(data: list) -> list[Finding]:
    if not isinstance(data, list):
        raise GateError("not a Gitleaks report")
    return [Finding("gitleaks", x["RuleID"], "CRITICAL", f'{x["File"]}:{x["StartLine"]}',
                    "rotate the secret, then remove it") for x in data]


PARSERS = {"trivy": parse_trivy, "snyk": parse_snyk, "gitleaks": parse_gitleaks}


def load_reports(directory: Path, required: list[str]) -> list[Finding]:
    """Reports are named <tool>-<anything>.json. A missing required tool fails closed."""
    findings: set[Finding] = set()
    seen = set()
    for path in sorted(directory.glob("*.json")):
        tool = path.stem.split("-")[0]
        if tool not in PARSERS:
            continue
        try:
            findings.update(PARSERS[tool](json.loads(path.read_text())))
        except (KeyError, TypeError, AttributeError, json.JSONDecodeError) as err:
            raise GateError(f"{path.name} is unreadable: {err!r}") from err
        seen.add(tool)
    if missing := set(required) - seen:
        raise GateError(f"no report from: {', '.join(sorted(missing))}")
    return sorted(findings, key=lambda f: (-SEVERITIES.index(f.severity), f.id, f.where))


def active_waivers(policy: dict, today: dt.date) -> tuple[set[str], list[str]]:
    """Return usable waiver IDs, plus problems with the rest. Every waiver needs an end."""
    good, problems = set(), []
    limit = dt.timedelta(days=policy["max_waiver_days"])
    for w in policy.get("waivers") or []:
        absent = [k for k in ("id", "reason", "owner", "ticket", "expires") if not w.get(k)]
        if absent:
            problems.append(f'{w.get("id", "?")}: missing {", ".join(absent)}')
        elif w["expires"] < today:
            problems.append(f'{w["id"]}: expired {w["expires"]}')
        elif w["expires"] - today > limit:
            problems.append(f'{w["id"]}: longer than {limit.days} days')
        else:
            good.add(w["id"])
    return good, problems


def evaluate(findings: list[Finding], policy: dict, today: dt.date) -> tuple[bool, str]:
    """Return (passed, markdown summary)."""
    waived_ids, problems = active_waivers(policy, today)
    threshold = SEVERITIES.index(policy["block_at"])
    blocked, waived, unfixable = [], [], []
    for f in findings:
        if SEVERITIES.index(f.severity) < threshold:
            continue
        # A leaked secret is never waivable: once pushed, it must be rotated.
        if f.id in waived_ids and f.tool != "gitleaks":
            waived.append(f)
        elif f.fix is None:
            unfixable.append(f)
        else:
            blocked.append(f)

    counts = (f"{len(findings)} findings: {len(blocked)} blocking, {len(waived)} waived, "
              f"{len(unfixable)} serious with no fix yet.")
    lines = [f'## Security gate: {"FAILED" if blocked else "PASSED"}', "", counts, ""]
    if blocked:
        lines += ["| Severity | Tool | ID | Where | Fix |", "|---|---|---|---|---|"]
        lines += [f"| {f.severity} | {f.tool} | {f.id} | {f.where} | {f.fix} |" for f in blocked] + [""]
    lines += [f"- No fix yet: {f.id} in {f.where}" for f in unfixable]
    lines += [f"- Waiver ignored: {p}" for p in problems]
    return not blocked, "\n".join(lines).rstrip() + "\n"
