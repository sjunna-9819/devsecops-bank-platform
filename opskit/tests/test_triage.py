import json

from opskit import triage


def state(waiting=None, last=None, ready=True, target="http", endpoints=True, events=()):
    status = {"image": "img:1", "restartCount": 3, "state": {"waiting": waiting} if waiting else {"running": {}},
              "lastState": {"terminated": last} if last else {}}
    pod = {"metadata": {"name": "api-1"},
           "spec": {"containers": [{"ports": [{"name": "http", "containerPort": 8080}]}]},
           "status": {"conditions": [{"type": "Ready", "status": "True" if ready else "False"}],
                      "containerStatuses": [status]}}
    slices = [{"endpoints": [{"addresses": ["10.0.0.1"], "conditions": {"ready": True}}]}] if endpoints else []
    return {"app": "api", "pods": [pod], "slices": slices, "events": list(events), "policies": [],
            "services": [{"spec": {"ports": [{"port": 8080, "targetPort": target}]}}]}


def problem(**kw):
    return triage.diagnose(state(**kw))[0].problem


def test_container_failures():
    assert "pulled" in problem(waiting={"reason": "ImagePullBackOff"}, ready=False)
    assert "memory" in problem(last={"reason": "OOMKilled", "exitCode": 137}, ready=False)
    assert "crashes" in problem(waiting={"reason": "CrashLoopBackOff"}, last={"exitCode": 1}, ready=False)


def test_probe_failure_quotes_the_event():
    event = {"reason": "Unhealthy", "message": "HTTP 404", "involvedObject": {"name": "api-1"}}
    result = triage.diagnose(state(ready=False, events=[event]))[0]
    assert "not ready" in result.problem and "HTTP 404" in result.evidence


def test_traffic_path_failures():
    assert "no endpoints" in problem(endpoints=False)
    assert "wrong port" in problem(target=9999)
    assert "No fault found" in problem()


def test_no_pods():
    assert "No pods" in triage.diagnose({**state(), "pods": []})[0].problem


def test_servicenow_payload():
    d = triage.diagnose(state(endpoints=False))
    assert "bank-dev/api" in json.loads(triage.render("api", "bank-dev", d, "servicenow"))["work_notes"]
