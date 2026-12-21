terraform {
  # This block is commented out since the project doesn't use Terraform Cloud
  # cloud {
  #   organization = "Finnish-Bias-Tracker"
  #
  #   workspaces {
  #     name = "finnish-bias-tracker"
  #   }
  # }

  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "finnish-bias-tracker"
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_availability_zones" "available" { state = "available" }