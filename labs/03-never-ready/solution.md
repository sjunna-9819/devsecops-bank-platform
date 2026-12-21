**Cause:** the readiness probe calls `/ready`, which returns 404. The app is fine; the check is wrong.

**Find it:** `kubectl describe pod` shows `Readiness probe failed: HTTP probe failed with statuscode: 404`.

**Fix:** set `probes.readiness` to `/actuator/health/readiness`.

**Know this:** a failing *readiness* probe removes the pod from the Service. A failing *liveness*
probe restarts it. A liveness probe that checks the database can restart every pod during a database
outage, so liveness should only test the process itself.
