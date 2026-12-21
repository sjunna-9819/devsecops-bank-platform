**Cause:** the Service sends traffic to `targetPort: 8081`, and the container listens on 8080.

**Find it:** follow the traffic: Service, then endpoints, then container.
```
kubectl get endpointslices -l kubernetes.io/service-name=accounts-api   # port 8081
kubectl get deploy accounts-api -o jsonpath='{..containerPort}'         # 8080
```
**Fix:** set `targetPort: http`. The port *name* stays correct if the number ever changes.

**Know this:** you might expect "connection refused" (502) here. You see a timeout (504) because the
NetworkPolicy allows only 8080 and drops 8081 first. Similar symptom to lab 4, different cause, so
look at the evidence before deciding.
