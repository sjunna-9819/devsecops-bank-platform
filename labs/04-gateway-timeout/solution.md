**Cause:** the web NetworkPolicy no longer allows egress to accounts-api. Packets are dropped
silently, so nginx waits and returns 504.

**Find it:**
```
kubectl logs deploy/web | tail                      # upstream timed out
kubectl exec deploy/web -- wget -qT3 -O- http://accounts-api:8080/actuator/health
kubectl describe networkpolicy web                  # no egress rule for accounts-api
```
**Fix:** restore `network.allowTo: [accounts-api]`. Do not delete the policy.

**Know this:** 502 means the upstream refused or broke the connection. 504 means it never answered.
Traffic needs both the caller's egress rule and the receiver's ingress rule.
