**Answer:** give exactly what the task needs, not admin. Admin in a namespace can read every Secret.
```
kubectl -n bank-dev create role log-reader --verb=get,list,watch --resource=pods,pods/log
kubectl -n bank-dev create rolebinding qa-log-reader --role=log-reader --serviceaccount=bank-dev:qa-viewer
kubectl -n bank-dev auth can-i get secrets --as=system:serviceaccount:bank-dev:qa-viewer    # no
```
**Know this:** `pods/log` is a separate resource from `pods`. In a bank, bind the role to an identity
provider group, so leavers lose access automatically, and record the approval in ServiceNow.
