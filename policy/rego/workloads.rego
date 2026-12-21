# Checks rendered manifests in CI, so developers hear about it before admission control does.
package main

import rego.v1

pod := input.spec.template.spec if input.kind in {"Deployment", "StatefulSet", "DaemonSet", "Job"}

containers contains c if some c in pod.containers

containers contains c if some c in pod.initContainers

fail(c, msg) := sprintf("%s/%s container %s: %s", [input.kind, input.metadata.name, c.name, msg])

deny contains fail(c, "must set allowPrivilegeEscalation: false") if {
	some c in containers
	not c.securityContext.allowPrivilegeEscalation == false
}

deny contains fail(c, "must use a read-only root filesystem") if {
	some c in containers
	not c.securityContext.readOnlyRootFilesystem == true
}

# A helper, because `not "ALL" in <missing field>` is undefined, which would let a container
# with no capabilities block pass. workloads_test.rego guards this.
drops_all(c) if "ALL" in c.securityContext.capabilities.drop

deny contains fail(c, "must drop ALL capabilities") if {
	some c in containers
	not drops_all(c)
}

deny contains fail(c, "needs a memory limit") if {
	some c in containers
	not c.resources.limits.memory
}

deny contains fail(c, "needs a readiness probe") if {
	input.kind == "Deployment"
	some c in pod.containers
	not c.readinessProbe
}

deny contains fail(c, "must not use the latest tag") if {
	some c in containers
	endswith(c.image, ":latest")
}

deny contains msg if {
	pod
	not pod.securityContext.runAsNonRoot == true
	msg := sprintf("%s/%s must set runAsNonRoot: true", [input.kind, input.metadata.name])
}

deny contains msg if {
	input.kind == "Service"
	input.spec.type in {"NodePort", "LoadBalancer"}
	msg := sprintf("Service/%s must be ClusterIP; publish through the ingress layer", [input.metadata.name])
}
