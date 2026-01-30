# Makefile
# Simplified workflow commands for model conversion

include envs/.env.sh

.PHONY: help build run-hetzner run-scaleway destroy-hetzner destroy-scaleway clean

help: ## Show this help message
	@echo "Model Conversion Workflow"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

build: ## Build the runner image
	podman build -t model-converter-runner .

run-hetzner: ## Run full workflow on Hetzner (provision + convert + cleanup)
	@echo "Starting Hetzner workflow..."
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e HETZNER_TOKEN=$(HETZNER_TOKEN) \
		-e HF_TOKEN=$(HF_TOKEN) \
		-e MODEL_NAME=$(MODEL_NAME) \
		-e OUTPUT_NAME=$(OUTPUT_NAME) \
		-e PRECISION=$(PRECISION) \
		-e AGGRESSIVE_CLEANUP=$(AGGRESSIVE_CLEANUP) \
		-e AUTO_CLEANUP=$(AUTO_CLEANUP) \
		model-converter-runner \
		/bin/bash -c "cd terraform/hetzner && tofu init && tofu apply -auto-approve -var='hetzner_token=$(HETZNER_TOKEN)' && sleep 15 && cd ../../ansible && ansible-playbook -i inventory.yml main.yml"

run-scaleway: ## Run full workflow on Scaleway (provision + convert + cleanup)
	@echo "Starting Scaleway workflow..."
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e SCALEWAY_TOKEN=$(SCALEWAY_TOKEN) \
		-e SCALEWAY_ORG=$(SCALEWAY_ORG) \
		-e HF_TOKEN=$(HF_TOKEN) \
		-e MODEL_NAME=$(MODEL_NAME) \
		-e OUTPUT_NAME=$(OUTPUT_NAME) \
		-e PRECISION=$(PRECISION) \
		-e AGGRESSIVE_CLEANUP=$(AGGRESSIVE_CLEANUP) \
		-e AUTO_CLEANUP=$(AUTO_CLEANUP) \
		model-converter-runner \
		/bin/bash -c "cd terraform/scaleway && tofu init && tofu apply -auto-approve -var='scaleway_access_key=$(SCALEWAY_ACCESS_KEY)' -var='scaleway_secret_key=$(SCALEWAY_SECRET_KEY)' -var='scaleway_organization_id=$(SCALEWAY_ORG)' && sleep 15 && cd ../../ansible && ansible-playbook -i inventory.yml main.yml"

provision-hetzner: ## Only provision Hetzner server
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e HETZNER_TOKEN=$(HETZNER_TOKEN) \
		model-converter-runner \
		/bin/bash -c "cd terraform/hetzner && tofu init && tofu apply -auto-approve -var='hetzner_token=$(HETZNER_TOKEN)'"

provision-scaleway: ## Only provision Scaleway server
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e SCALEWAY_TOKEN=$(SCALEWAY_TOKEN) \
		-e SCALEWAY_ORG=$(SCALEWAY_ORG) \
		model-converter-runner \
		/bin/bash -c "cd terraform/scaleway && tofu init && tofu apply -auto-approve -var='scaleway_access_key=$(SCALEWAY_ACCESS_KEY)' -var='scaleway_secret_key=$(SCALEWAY_SECRET_KEY)' -var='scaleway_organization_id=$(SCALEWAY_ORG)'"

convert: ## Only run conversion on existing server
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e HF_TOKEN=$(HF_TOKEN) \
		-e MODEL_NAME=$(MODEL_NAME) \
		-e OUTPUT_NAME=$(OUTPUT_NAME) \
		-e PRECISION=$(PRECISION) \
		-e AGGRESSIVE_CLEANUP=$(AGGRESSIVE_CLEANUP) \
		model-converter-runner \
		/bin/bash -c "cd ansible && ansible-playbook -i inventory.yml main.yml"

destroy-hetzner: ## Destroy Hetzner infrastructure
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e HETZNER_TOKEN=$(HETZNER_TOKEN) \
		model-converter-runner \
		/bin/bash -c "cd terraform/hetzner && tofu destroy -auto-approve -var='hetzner_token=$(HETZNER_TOKEN)'"

destroy-scaleway: ## Destroy Scaleway infrastructure
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		-e SCALEWAY_TOKEN=$(SCALEWAY_TOKEN) \
		-e SCALEWAY_ORG=$(SCALEWAY_ORG) \
		model-converter-runner \
		/bin/bash -c "cd terraform/scaleway && tofu destroy -auto-approve -var='scaleway_access_key=$(SCALEWAY_ACCESS_KEY)' -var='scaleway_secret_key=$(SCALEWAY_SECRET_KEY)' -var='scaleway_organization_id=$(SCALEWAY_ORG)'"

shell: ## Open interactive shell in runner container
	podman run --rm -it \
		-v $(PWD):/workspace \
		-v $(PWD)/ansible/ssh_keys:/workspace/ansible/ssh_keys \
		model-converter-runner \
		/bin/bash

clean: ## Clean up local files
	rm -rf ansible/ssh_keys/*
	rm -rf ansible/inventory.yml
	rm -rf terraform/*/terraform.tfstate*
	rm -rf terraform/*/.terraform*
	rm -rf .terraform*