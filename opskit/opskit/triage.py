"""First-pass diagnosis for "my app is down" tickets.

diagnose() is a pure function over `kubectl get -o json` data, so every rule is unit
tested without a cluster. collect() is the only part that talks to Kubernetes.
"""

from __future__ import annotations

import json
import subprocess
from dataclasses import asdict, dataclass


@dataclass(frozen=True)
class Diagnosis:
    problem: str
    evidence: str
    owner: str
    next_step: str


def collect(namespace: str, app: str, context: str | None = None) -> dict:
    base = ["kubectl"] + (["--context", context] if context else []) + ["-n", namespace, "get", "-o", "json"]

    def get(*args: str) -> list[dict]:
        out = subprocess.run([*base, *args], capture_output=True, text=True, timeout=30, check=False)
        if out.returncode:
            raise RuntimeError(out.stderr.strip())
        return json.loads(out.stdout)["items"]

    label = ["-l", f"app.kubernetes.io/name={app}"]
    return {
        "app": app,
        "pods": get("pods", *label),
        "services": get("services", *label),
        "slices": get("endpointslices", "-l", f"kubernetes.io/service-name={app}"),
        "events": get("events"),
        "policies": get("networkpolicies"),
    }


def _container(pod: dict, status: dict) -> Diagnosis | None:
    name = pod["metadata"]["name"]
    waiting = status.get("state", {}).get("waiting") or {}
    ended = status.get("lastState", {}).get("terminated") or status.get("state", {}).get("terminated") or {}
    reason = waiting.get("reason", "")

    if reason in ("ErrImagePull", "ImagePullBackOff", "InvalidImageName"):
        return Diagnosis("Image cannot be pulled", f'{name}: {status["image"]}: {waiting.get("message", reason)}',
                         "DevOps", "Check the tag exists in the registry, then the pull secret and registry access.")
    if reason in ("CreateContainerConfigError", "CreateContainerError"):
        return Diagnosis("Container cannot be created", f'{name}: {waiting.get("message", reason)}', "DevOps",
                         "Check that referenced Secrets and ConfigMaps exist, and the securityContext.")
    if ended.get("reason") == "OOMKilled" or ended.get("exitCode") == 137:
        return Diagnosis("Container killed, most likely out of memory",
                         f'{name}: {ended.get("reason")}, exit {ended.get("exitCode")}, '
                         f'{status["restartCount"]} restarts',
                         "DevOps + App team", "Compare usage with the limit; raise the limit or fix the leak.")
    if reason == "CrashLoopBackOff" or ended.get("exitCode"):
        return Diagnosis("Application crashes on start", f'{name}: exit {ended.get("exitCode")}, '
                         f'{status["restartCount"]} restarts', "App team",
                         f"Read `kubectl logs {name} --previous`.")
    return None


def diagnose(state: dict) -> list[Diagnosis]:
    pods = [p for p in state["pods"] if not p["metadata"].get("deletionTimestamp")]
    if not pods:
        return [Diagnosis("No pods exist", f'no pods labelled {state["app"]}', "DevOps",
                          "Check replicas, quota and admission denials in the ReplicaSet events.")]
    found: list[Diagnosis] = []
    for pod in pods:
        name = pod["metadata"]["name"]
        status = pod.get("status", {})
        conditions = {c["type"]: c for c in status.get("conditions", [])}
        if conditions.get("PodScheduled", {}).get("status") == "False":
            found.append(Diagnosis("Pod cannot be scheduled", f'{name}: {conditions["PodScheduled"].get("message")}',
                                   "Platform", "Check node capacity, requests, taints and quota."))
            continue
        hits = [d for c in status.get("containerStatuses", []) if (d := _container(pod, c))]
        found += hits
        if not hits and conditions.get("Ready", {}).get("status") != "True":
            probe = [e["message"] for e in state["events"]
                     if e.get("reason") == "Unhealthy" and e["involvedObject"]["name"] == name]
            found.append(Diagnosis("Pod runs but is not ready", f"{name}: {probe[-1] if probe else 'no probe event'}",
                                   "DevOps", "Check the probe's path and port, then the app's dependencies."))
    if found:
        return found

    # All pods are healthy, so look at the path that traffic takes to reach them.
    ready = [a for s in state["slices"] for e in s.get("endpoints") or []
             if e.get("conditions", {}).get("ready") for a in e["addresses"]]
    if not ready:
        return [Diagnosis("Service has no endpoints", "pods are Ready but nothing matches the Service", "DevOps",
                          "Compare the Service selector with the pod labels.")]
    listening = {p["containerPort"] for pod in pods for c in pod["spec"]["containers"] for p in c.get("ports", [])}
    names = {p.get("name") for pod in pods for c in pod["spec"]["containers"] for p in c.get("ports", [])}
    for svc in state["services"]:
        for port in svc["spec"].get("ports", []):
            target = port.get("targetPort", port["port"])
            if target not in listening | names:
                return [Diagnosis("Service points at the wrong port", f"targetPort {target}, container has "
                                  f"{sorted(listening)}", "DevOps", "Correct targetPort in the Helm values.")]
    rules = [p["metadata"]["name"] for p in state["policies"]]
    return [Diagnosis("No fault found in the pods or Service", f"NetworkPolicies present: {', '.join(rules) or 'none'}",
                      "DevOps", "Test from the calling pod; a timeout suggests NetworkPolicy, a refusal suggests a port.")]


def render(app: str, namespace: str, results: list[Diagnosis], fmt: str) -> str:
    # The same failure usually hits every replica: report each problem once.
    unique = list({d.problem: d for d in results}.values())
    if fmt == "json":
        return json.dumps([asdict(d) for d in unique], indent=2)
    notes = "\n\n".join(f"Problem:   {d.problem}\nEvidence:  {d.evidence}\nOwner:     {d.owner}\n"
                        f"Next step: {d.next_step}" for d in unique)
    if fmt == "servicenow":  # body for PATCH /api/now/table/incident/{sys_id}
        return json.dumps({"work_notes": f"[automated triage] {namespace}/{app}\n\n{notes}"}, indent=2)
    return notes
