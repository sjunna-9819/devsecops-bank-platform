**Cause:** the limit is too low for a JVM. The kernel kills the process (exit code 137 = 128 + SIGKILL),
so there is no time to log anything.

**Find it:** `kubectl describe pod` shows `Last State: Terminated, Reason: OOMKilled`. Compare with
`kubectl top pod` on the healthy pod.

**Fix:** restore the 512Mi limit.

**Know this:** a Java process uses more than its heap (metaspace, threads, buffers), which is why the
image sets `MaxRAMPercentage=70`. `OOMKilled` comes from the kernel; `OutOfMemoryError` comes from
the JVM and does leave a log.
