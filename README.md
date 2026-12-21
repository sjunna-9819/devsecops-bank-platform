# DevSecOps bank platform

A small banking app delivered the way a regulated company would do it: every change is tested,
scanned, signed, policy-checked and deployed with Helm to a locked-down Kubernetes namespace.
The app is simple on purpose. **The delivery platform is the project.**

```mermaid
flowchart LR
  dev[Pull request] --> check[Check<br/>tests, lint, OPA policy]
  dev --> build[Build image<br/>unit tests inside]
  build --> scan[Scan<br/>Gitleaks, Trivy, Snyk]
  scan --> gate{Python<br/>security gate}
  gate -- blocked --> dev
  gate -- passed --> kind[Integration<br/>kind + smoke + ZAP]
  check --> pub
  kind --> pub[Publish on main<br/>push, SBOM, Cosign]
  pub --> approve{Approval +<br/>change number}
  approve --> verify[Verify signature] --> helm[Helm deploy by digest]
  helm --> admit{Admission<br/>control} --> run[Running pods]
```

## Run it

Needs Docker (or Colima), minikube, kubectl, Helm 4, jq and Python 3.11+.

```
make setup      # Python tools
make all        # check, build, scan, cluster, deploy, smoke: the whole pipeline
make open       # http://localhost:8080
```

`make help` lists each step. With Colima, run `colima start` first after a reboot.

## Learn it

| Read | For |
|---|---|
| [docs/learning-path.md](docs/learning-path.md) | A two-week plan. **Start here.** |
| [docs/how-it-works.md](docs/how-it-works.md) | Every design decision and its reason |
| [labs/](labs) | Nine broken-environment tickets to solve: `labs/lab.sh list` |

## Layout

| Path | What |
|---|---|
| `apps/` | Java (Spring Boot) API and JavaScript frontend |
| `opskit/` | Python: security gate and ticket triage |
| `charts/app-service/` | One reusable, hardened Helm chart |
| `deploy/` | Values per service and per environment |
| `policy/` | Gate policy, OPA rules, admission policy |
| `scripts/` | The pipeline steps, called by every CI system |
| `.github/workflows/`, `Jenkinsfile`, `azure-pipelines.yml` | Three CI systems, same scripts |

## Limits

- GitHub Actions is the complete pipeline. Jenkins and Azure DevOps show the same stages, but stop
  before publishing and production deployment.
- Aqua's commercial platform needs a licence. Trivy is Aqua's open-source scanner.
- Snyk runs only when `SNYK_TOKEN` is set. Locally it also needs `npm install -g snyk`.
- The OpenShift values are rendered and policy-checked, not run on a real OpenShift cluster.
- The API keeps data in memory, so production values (2+ replicas) would show different balances
  per pod. A real service needs a database.
