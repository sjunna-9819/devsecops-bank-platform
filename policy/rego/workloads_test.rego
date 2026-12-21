package main

import rego.v1

good := {"kind": "Deployment", "metadata": {"name": "x"}, "spec": {"template": {"spec": {
	"securityContext": {"runAsNonRoot": true},
	"containers": [{
		"name": "app", "image": "r/x:1", "readinessProbe": {},
		"resources": {"limits": {"memory": "1Mi"}},
		"securityContext": {
			"allowPrivilegeEscalation": false, "readOnlyRootFilesystem": true,
			"capabilities": {"drop": ["ALL"]},
		},
	}],
}}}}

test_good_passes if count(deny) == 0 with input as good

test_bare_deployment_fails_everything if {
	bad := {"kind": "Deployment", "metadata": {"name": "x"}, "spec": {"template": {"spec": {"containers": [{"name": "app", "image": "r/x:latest"}]}}}}
	count(deny) == 7 with input as bad
}

test_nodeport_denied if {
	count(deny) == 1 with input as {"kind": "Service", "metadata": {"name": "x"}, "spec": {"type": "NodePort"}}
}
