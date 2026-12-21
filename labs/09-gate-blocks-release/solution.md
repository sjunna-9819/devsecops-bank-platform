**Answer:** keep the gate on and record a waiver that ends. Add to `reports/lab09/policy.yaml`:
```yaml
waivers:
  - id: CVE-2099-0001
    reason: vulnerable function is not reachable; upgrade planned
    owner: accounts-team
    ticket: SEC-481
    expires: <a date about 14 days from today>
```
**Know this:** try things in this order: upgrade, then remove the package, then mitigate, then waive. The gate
ignores a waiver that has no owner, has no ticket, has expired or lasts more than 30 days.
In real life the change is a pull request that security approves, which is your audit trail.
