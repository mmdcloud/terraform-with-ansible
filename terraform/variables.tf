variable "gcp_location" {
  type = string
  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]$", var.source_location))
    error_message = "Must be a valid GCP region (e.g., us-central1)"
  }
}

variable "gcp_project" {
  type = string
}

variable "aws_location" {
  type = string
}