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

variable "aws_public_subnets" {
  type        = list(string)
  description = "Public Subnet CIDR values"
}

variable "aws_private_subnets" {
  type        = list(string)
  description = "Private Subnet CIDR values"
}

variable "aws_database_subnets" {
  type        = list(string)
  description = "Private Subnet CIDR values"
}

variable "aws_azs" {
  type        = list(string)
  description = "Availability Zones"
}

variable "gcp_instance_count" {
  description = "Number of GCP instances to create"
  type        = number
  default     = 10
}

variable "aws_instance_count" {
  description = "Number of AWS EC2 instances to create"
  type        = number
  default     = 10
}