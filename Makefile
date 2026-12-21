.DEFAULT_GOAL := help
.PHONY: help setup check build scan cluster deploy smoke dast all open clean

help: ## Show commands
	@grep -E '^[a-z]+:.*##' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  make %-9s %s\n", $$1, $$2}'
setup: ## Install the Python tools into .venv
	python3 -m venv .venv && .venv/bin/pip install -q -e 'opskit[dev]'
check: ## Lint, unit test and policy-check everything
	scripts/check.sh
build: ## Build both images (runs their tests)
	scripts/build.sh
scan: ## Scan both images and apply the security gate
	scripts/scan.sh
cluster: ## Start the local Kubernetes cluster
	scripts/cluster.sh up
deploy: ## Deploy to the local cluster with Helm
	scripts/deploy.sh dev
smoke: ## Test the deployed app end to end
	scripts/smoke.sh
dast: ## Scan the running app with OWASP ZAP
	scripts/dast.sh
all: check build scan cluster deploy smoke ## The whole pipeline, locally
open: ## Serve the app on http://localhost:8080
	kubectl --context devsecops -n bank-dev port-forward svc/web 8080:8080
clean: ## Delete the cluster and reports
	scripts/cluster.sh down; rm -rf reports
