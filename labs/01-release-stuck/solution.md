**Cause:** the image tag does not exist, so the new pod is in `ImagePullBackOff`. The old pod keeps
serving because the chart sets `maxUnavailable: 0`.

**Find it:** `kubectl get pods`, then `kubectl describe pod <new-pod>` and read Events. "Not found"
means a wrong tag. "No such host" (what you see here, because `bank.local` is a made-up registry)
means the node cannot resolve the registry. "Unauthorized" means a pull secret. A timeout means network or proxy.

**Fix:** `helm rollback accounts-api`, then ask the team which tag they really published.

**Prevent:** deploy by digest from the pipeline, so nobody types a tag.
