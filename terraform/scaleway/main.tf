# terraform/scaleway/main.tf
# Scaleway infrastructure with OpenTofu

terraform {
  required_providers {
    scaleway = {
      source  = "scaleway/scaleway"
      version = "~> 2.38"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
  required_version = ">= 1.6"
}

provider "scaleway" {
  access_key      = var.scaleway_access_key
  secret_key      = var.scaleway_secret_key
  organization_id = var.scaleway_organization_id
  zone            = var.zone
  region          = var.region
}

# Variables
variable "scaleway_access_key" {
  description = "Scaleway access key"
  type        = string
  sensitive   = true
}

variable "scaleway_secret_key" {
  description = "Scaleway secret key"
  type        = string
  sensitive   = true
}

variable "scaleway_organization_id" {
  description = "Scaleway organization ID"
  type        = string
}

variable "server_name" {
  description = "Server name"
  type        = string
  default     = "model-converter"
}

variable "server_type" {
  description = "Server type"
  type        = string
  default     = "POP2-32C-128G" # 32 cores, 128GB RAM
}

variable "zone" {
  description = "Scaleway zone"
  type        = string
  default     = "fr-par-1"
}

variable "region" {
  description = "Scaleway region"
  type        = string
  default     = "fr-par"
}

# Generate SSH key
resource "tls_private_key" "ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Save private key locally
resource "local_file" "private_key" {
  content         = tls_private_key.ssh_key.private_key_pem
  filename        = "${path.module}/../../ansible/ssh_keys/model-converter-key"
  file_permission = "0600"
}

# Save public key locally
resource "local_file" "public_key" {
  content         = tls_private_key.ssh_key.public_key_openssh
  filename        = "${path.module}/../../ansible/ssh_keys/model-converter-key.pub"
  file_permission = "0644"
}

# Upload SSH key to Scaleway
resource "scaleway_account_ssh_key" "default" {
  name       = "model-converter-key"
  public_key = tls_private_key.ssh_key.public_key_openssh
}

# Create server
resource "scaleway_instance_server" "converter" {
  name  = var.server_name
  type  = var.server_type
  image = "ubuntu_jammy" # Ubuntu 22.04
  zone  = var.zone

  tags = ["model-conversion", "managed-by-opentofu"]

  lifecycle {
    create_before_destroy = false
  }
}

# Outputs
output "server_ip" {
  description = "Server public IP address"
  value       = scaleway_instance_server.converter.public_ip
}

output "server_name" {
  description = "Server name"
  value       = scaleway_instance_server.converter.name
}

output "server_type" {
  description = "Server type"
  value       = scaleway_instance_server.converter.type
}

output "ssh_private_key_path" {
  description = "Path to SSH private key"
  value       = local_file.private_key.filename
}

# Generate Ansible inventory
resource "local_file" "ansible_inventory" {
  content = templatefile("${path.module}/templates/inventory.tpl", {
    server_ip            = scaleway_instance_server.converter.public_ip
    ssh_private_key_path = "/workspace/ansible/ssh_keys/model-converter-key"
    server_name          = scaleway_instance_server.converter.name
    cloud_provider       = "scaleway"
  })
  filename = "${path.module}/../../ansible/inventory.yml"
}