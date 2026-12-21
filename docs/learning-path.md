# Two-week plan

About 90 minutes a day. **The rule: explain each topic out loud.** If you cannot say it simply, read it again.

| Day | Do | You can now explain |
|---|---|---|
| 1 | `make all`, `make open`. Read `README.md` | The whole flow in two minutes |
| 2 | Read both Dockerfiles. Run `docker history` on an image | Multi-stage builds, layers, non-root |
| 3 | Read `charts/app-service`. Run `helm template web charts/app-service -f deploy/web.yaml --set image.repository=x,image.tag=1` | Helm templates, values, releases |
| 4 | Labs 1, 2, 3 | Image pulls, crashes, probes |
| 5 | Labs 4, 5, 6 | NetworkPolicy, memory, Services |
| 6 | Read `.github/workflows/ci.yml` and `service.yml` | Reusable workflows, matrix, permissions |
| 7 | Push to your GitHub, open a pull request, watch it run | Real pipeline runs |
| 8 | Read `opskit/gate.py` and its tests. Add a rule: MEDIUM blocks in prod | Python, testing, scanner formats |
| 9 | Create a free Snyk account, add `SNYK_TOKEN`, compare Snyk with Trivy | Why the two tools disagree |
| 10 | Break security on purpose (below) | What each layer catches |
| 11 | Labs 7, 8, 9 | RBAC, Helm state, waivers |
| 12 | Read `Jenkinsfile` and `azure-pipelines.yml` next to `ci.yml` | Moving between CI systems |
| 13 | Free Red Hat Developer Sandbox: deploy with `env-openshift.yaml` | SCC, Routes, `oc` |
| 14 | Explain the whole platform out loud, timed | The full story, end to end |

## Day 10: break security on purpose

Predict which layer stops each one, then try it.

1. Add `USER root` at the end of a Dockerfile, then `make build scan deploy`.
2. Remove `readOnlyRootFilesystem` from the chart, then `make check`.
3. `kubectl --context devsecops -n bank-dev run test --image=nginx:latest`
4. Delete `reports/scan-web/trivy-image.json`, then `.venv/bin/python -m opskit gate reports/scan-web`.
5. Delete the Content-Security-Policy line in `apps/web/nginx.conf`, then `make build deploy dast`.

Undo each change before the next one.

## How to solve a lab

`labs/lab.sh start 1`, read the ticket, and use `kubectl` first. Write one sentence naming the cause
*before* you fix anything. Then try `.venv/bin/python -m opskit triage accounts-api --context devsecops`,
fix it, and run `labs/lab.sh check 1`. Read the solution last. For lab 4, triage finds nothing wrong
with the pods: that is correct, and the network is left for you to find.
