**Cause:** the root filesystem is read-only and `tmpVolume` was turned off. Tomcat cannot create its
work folder in `/tmp`, so the app exits.

**Find it:** `kubectl logs <pod> --previous`. The current container may have no logs yet; `--previous`
shows the one that crashed.

**Fix:** set `tmpVolume: true` again. Do not disable `readOnlyRootFilesystem`: a small writable
`/tmp` solves the problem and an attacker still cannot change the application files.

**Prevent:** run containers locally with `docker run --read-only --tmpfs /tmp`, so laptops match.
