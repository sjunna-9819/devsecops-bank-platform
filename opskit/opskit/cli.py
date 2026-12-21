from __future__ import annotations

import argparse
import datetime as dt
import os
import sys
from pathlib import Path

import yaml

from . import gate, triage


def run_gate(args: argparse.Namespace) -> int:
    policy = yaml.safe_load(args.policy.read_text())
    try:
        findings = gate.load_reports(args.reports, policy["required_tools"])
    except gate.GateError as err:
        print(f"Security gate: FAILED (no decision possible): {err}", file=sys.stderr)
        return 2
    passed, summary = gate.evaluate(findings, policy, dt.date.today())
    print(summary)
    if path := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(path, "a") as f:
            f.write(summary)
    return 0 if passed else 1


def run_triage(args: argparse.Namespace) -> int:
    try:
        state = triage.collect(args.namespace, args.app, args.context)
    except RuntimeError as err:
        print(f"Cannot read the cluster: {err}", file=sys.stderr)
        return 2
    print(triage.render(args.app, args.namespace, triage.diagnose(state), args.format))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(prog="opskit")
    sub = parser.add_subparsers(required=True)

    g = sub.add_parser("gate", help="decide whether scan results allow a release")
    g.add_argument("reports", type=Path)
    g.add_argument("--policy", type=Path, default=Path("policy/security-gate.yaml"))
    g.set_defaults(func=run_gate)

    t = sub.add_parser("triage", help="diagnose a broken application")
    t.add_argument("app")
    t.add_argument("-n", "--namespace", default="bank-dev")
    t.add_argument("--context")
    t.add_argument("--format", choices=["text", "json", "servicenow"], default="text")
    t.set_defaults(func=run_triage)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
