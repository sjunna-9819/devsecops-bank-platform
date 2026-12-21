# How it works, and why

## The security layers

Each layer catches what the one before it misses.

| Stage | Control | Stops | File |
|---|---|---|---|
| Code | Gitleaks | Leaked passwords and keys | `scripts/scan.sh` |
| Code | CodeQL | Injection and similar bugs in our code | `.github/workflows/ci.yml` |
| Dependencies | Snyk | Vulnerable libraries | `scripts/scan.sh` |
| Image | Trivy | Vulnerable OS packages and libraries | `scripts/scan.sh` |
| Manifests | OPA / Conftest | Root users, missing limits | `policy/rego/` |
| Running app | OWASP ZAP | Missing security headers | `scripts/dast.sh` |
| Release | Cosign + SBOM | Swapped images; "are we affected?" | `ci.yml`, `deploy.yml` |
| Cluster | Pod Security, admission policy | Anyone bypassing the pipeline | `policy/admission/` |
| Runtime | NetworkPolicy, read-only filesystem | An attacker moving around | `charts/app-service/` |

## Decisions worth explaining

**Thin pipelines.** YAML only calls `scripts/`. The same steps run on a laptop, GitHub Actions, Jenkins
and Azure DevOps, so moving between CI systems is cheap and failures can be reproduced locally.

**Build once, promote the same image.** CI tests an image, then publishes *that file*. Rebuilding for
production could pull in different packages from the ones you tested.

**One gate for all scanners.** Trivy, Snyk and Gitleaks produce different JSON. `opskit/gate.py` turns
them into one list and applies one policy. It *fails closed*: a missing or broken report blocks the
release, because "no results" is not "no problems". Issues with no fix are reported, not blocked,
because blocking them only teaches teams to bypass the gate.

**Waivers expire.** Each needs an owner, reason, ticket and an end date within 30 days. Secrets can
never be waived: rotate them first, because deleting a secret from Git does not remove it from history.

**Digests and signatures.** A tag can be moved; a digest is the hash of the content. The deploy job
turns the tag into a digest, verifies it was signed by our `main` workflow, and deploys that digest.
Signing is keyless: the identity comes from GitHub's OIDC token, so there is no key to steal.

**Actions pinned to a commit.** In March 2026 attackers moved nearly all version tags of
`aquasecurity/trivy-action` to code that stole CI secrets (CVE-2026-33634). Workflows pinned to a commit
from before the attack were not redirected. This repository also runs Trivy as a versioned container.
Next step for a bank: mirror images into Artifactory and pin those by digest too.

**Least privilege in CI.** Jobs that run pull request code have read-only tokens. Only `publish` can
write packages or sign, and it never runs that code.

**No CPU limit, but a memory limit.** CPU can be shared, and a limit slows an app even on an idle node.
Memory cannot be shared back, so a limit protects the neighbours. Some companies require both.

## A real example from building this

The first scan **blocked** the frontend: 4 critical and 2 high CVEs in nginx. `apk upgrade` did not help,
because the official nginx image pins its nginx package. The fix was to build on plain Alpine and
install its patched nginx. The scan then passed, with no waiver.

Adding Snyk then **blocked** the API: a HIGH vulnerability in Jackson (CVE-2026-142546), five days old,
that Trivy did not report for the same version. Our code does not use the affected feature, but
the fix was one line, so patching was cheaper than arguing for a waiver. Upgrading Spring Boot would not
have helped: its newest release still used the affected version, so `pom.xml` overrides that library.

The frontend "passed" Snyk with 0 dependencies scanned, because Snyk skips development
dependencies. Always check *how much* a scanner looked at, not only its result.

A policy unit test also found a hole: `not "ALL" in c.securityContext.capabilities.drop` does not fire when the
field is *missing*, so the least secure containers passed. Test your policies with bad input.

## Docker, Podman and OpenShift

| | Docker | Podman |
|---|---|---|
| Background service | A daemon, usually root | None |
| Default user | Root daemon | Rootless |
| Commands | `docker build` | `podman build` (same) |

The scripts take `ENGINE=podman`.

| Kubernetes | OpenShift |
|---|---|
| Any user unless you restrict it | A random high UID per project, always in group 0 |
| Pod Security Standards | Security Context Constraints (SCC) |
| Ingress | Route (Ingress also works) |
| `kubectl` | `oc` (includes every kubectl command) |

The usual OpenShift ticket is "permission denied, but it works in Docker". The image expected a fixed
user. Make the files readable by group 0 (`chgrp -R 0 dir && chmod -R g=u dir`) and do not set
`runAsUser`. Granting the `anyuid` SCC is the wrong fix. `deploy/env-openshift.yaml` applies this.
