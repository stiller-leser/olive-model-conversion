# terraform/hetzner/main.tf
# Hetzner Cloud infrastructure with OpenTofu

terraform {
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.45"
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

provider "hcloud" {
  token = var.hetzner_token
}

# Variables
variable "hetzner_token" {
  description = "Hetzner Cloud API Token"
  type        = string
  sensitive   = true
}

variable "server_name" {
  description = "Server name"
  type        = string
  default     = "model-converter"
}

variable "server_type" {
  description = "Server type"
  type        = string
  default     = "ccx53" # 16 vCPUs, 64GB RAM
}

variable "location" {
  description = "Server location"
  type        = string
  default     = "nbg1"
}

variable "image" {
  description = "Server image"
  type        = string
  default     = "ubuntu-22.04"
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

# Upload SSH key to Hetzner
resource "hcloud_ssh_key" "default" {
  name       = "model-converter-key"
  public_key = tls_private_key.ssh_key.public_key_openssh
}

# Create server
resource "hcloud_server" "converter" {
  name        = var.server_name
  server_type = var.server_type
  location    = var.location
  image       = var.image
  ssh_keys    = [hcloud_ssh_key.default.id]

  labels = {
    purpose = "model-conversion"
    managed = "opentofu"
  }

  lifecycle {
    create_before_destroy = false
  }
}

# Outputs
output "server_ip" {
  description = "Server public IP address"
  value       = hcloud_server.converter.ipv4_address
}

output "server_name" {
  description = "Server name"
  value       = hcloud_server.converter.name
}

output "server_type" {
  description = "Server type"
  value       = hcloud_server.converter.server_type
}

output "ssh_private_key_path" {
  description = "Path to SSH private key"
  value       = local_file.private_key.filename
}

# Generate Ansible inventory
resource "local_file" "ansible_inventory" {
  content = templatefile("${path.module}/templates/inventory.tpl", {
    server_ip            = hcloud_server.converter.ipv4_address
    ssh_private_key_path = "/workspace/ansible/ssh_keys/model-converter-key"
    server_name          = hcloud_server.converter.name
    cloud_provider       = "hetzner"
  })
  filename = "${path.module}/../../ansible/inventory.yml"
}