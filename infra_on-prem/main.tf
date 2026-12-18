terraform {
  cloud {
    organization = "Finnish-Bias-Tracker"

    workspaces {
      name = "finnish-bias-tracker-on-prem"
    }
  }

  required_version = ">= 1.5"

  # No cloud API on-prem: Terraform reaches the Lian-Li over SSH only.
  # terraform_data is built into Terraform (no extra provider needed);
  # "local" is used to render/keep the rendered bootstrap script for review.
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

variable "host" {
  description = "LAN IP or hostname of the on-prem server (give it a DHCP reservation or static IP)"
  type        = string
  default     = "192.168.1.50" # TODO: set to the Lian-Li's real address later on
}

variable "ssh_user" {
  description = "Existing sudo-capable user used for the first bootstrap (created during the OS install)"
  type        = string
  default     = "admin"
}

variable "ssh_private_key_path" {
  description = "Path to the SSH private key matching the public key installed on the server"
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "ssh_public_key_path" {
  description = "Path to your SSH public key (installed for the deploy user)"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "lan_cidr" {
  description = "LAN CIDR allowed to reach SSH"
  type        = string
  default     = "192.168.1.0/24"
}

variable "enable_gpu" {
  description = "Install the NVIDIA driver and container toolkit (RTX 3080)"
  type        = bool
  default     = true
}

variable "nvidia_driver_package" {
  description = "NVIDIA driver package from Ubuntu's repos (RTX 3080 = Ampere, supported by 550+)"
  type        = string
  default     = "nvidia-driver-550-server"
}

# Hardware reference (informational, not enforced by Terraform):
#   CPU: AMD Ryzen 5 5600 (6c/12t) | GPU: NVIDIA RTX 3080 (10 GB VRAM) | RAM: 32 GB
