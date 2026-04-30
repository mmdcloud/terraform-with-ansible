terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.8.1"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = var.aws_location
}

provider "google" {
  region  = var.gcp_location
  project = var.gcp_project
}

provider "vault" {}