**Cause:** Helm stores each release's state in a Secret. The agent died before Helm could write the
result, so the release is stuck in `pending-upgrade`.

**Find it:** `helm history accounts-api` and `helm status accounts-api`.

**Fix:** make sure no deployment is really running, then `helm rollback accounts-api <last good revision>`.
Do not run `helm uninstall`: it removes the live application.

**Prevent:** `--rollback-on-failure` (`--atomic` in Helm 3) handles failed deploys, but not a killed
agent. Allow one deployment at a time (`concurrency` in GitHub Actions, `disableConcurrentBuilds` in Jenkins).
