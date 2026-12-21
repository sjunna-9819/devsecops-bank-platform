# INC0010009 · P2 · Security gate is blocking our release
**From:** Release manager

The gate stops us on CVE-2099-0001 in `example-parser`. The team says the upgrade takes two weeks and
the vulnerable function is never called. Security agreed under ticket SEC-481. Can you switch the gate off?

Try it: `.venv/bin/python -m opskit gate reports/lab09 --policy reports/lab09/policy.yaml`
