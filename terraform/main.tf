# ----------------------------------------------------------------------------------
# AWS Configuration
# ----------------------------------------------------------------------------------
module "aws_vpc" {
  source                  = "./modules/aws/vpc"
  vpc_name                = "aws-vpc"
  vpc_cidr                = "10.0.0.0/16"
  azs                     = var.aws_azs
  public_subnets          = var.aws_public_subnets
  private_subnets         = var.aws_private_subnets
  database_subnets        = var.aws_database_subnets
  enable_dns_hostnames    = true
  enable_dns_support      = true
  create_igw              = true
  map_public_ip_on_launch = true
  enable_nat_gateway      = true
  single_nat_gateway      = false
  one_nat_gateway_per_az  = true
  tags = {
    Project = "terraform-ansible"
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = ["099720109477"]
}

data "aws_key_pair" "key_pair" {
  key_name = "madmaxkeypair"
}

module "aws_instance" {
  source                      = "./modules/aws/ec2"
  name                        = "destination-test-instance"
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t2.micro"
  associate_public_ip_address = true
  key_name                    = data.aws_key_pair.key_pair.key_name
  subnet_id                   = module.destination_vpc.public_subnets[0]
  security_groups             = [module.destination_test_instance_sg.id]
  user_data                   = filebase64("${path.module}/scripts/user_data.sh")
}

# ----------------------------------------------------------------------------------
# GCP Configuration
# ----------------------------------------------------------------------------------
module "gcp_vpc" {
  source                          = "./modules/gcp/vpc"
  vpc_name                        = "gcp-vpc"
  delete_default_routes_on_create = false
  auto_create_subnetworks         = false
  routing_mode                    = "REGIONAL"
  subnets = [
    {
      ip_cidr_range            = "10.1.0.0/16"
      name                     = "source-subnet"
      private_ip_google_access = true
      purpose                  = "PRIVATE"
      region                   = var.source_location
      role                     = "ACTIVE"
    }
  ]
  firewall_data = [
    {
      name = "gcp-dms-firewall-ingress"
      source_ranges = [
        "10.0.0.0/16",
        "10.2.0.0/20",
        "10.0.1.0/24",
        "10.0.2.0/24",
        "10.0.3.0/24"
      ]
      direction = "INGRESS"
      allow_list = [
        {
          protocol = "tcp"
          ports    = ["3306"]
        }
      ]
    },
    {
      name = "gcp-dms-firewall-ssh"
      source_ranges = [
        "0.0.0.0/0"
      ]
      direction = "INGRESS"
      allow_list = [
        {
          protocol = "tcp"
          ports    = ["22"]
        }
      ]
    },
    {
      name               = "gcp-dms-firewall-egress"
      destination_ranges = ["10.0.0.0/16", "10.2.0.0/20"]
      direction          = "EGRESS"
      allow_list = [
        {
          protocol = "tcp"
          ports    = ["3306"]
        }
      ]
    }
  ]
}

resource "google_compute_address" "gcp_vm_ip" {
  name = "gcp-vm-public-ip"
}

module "gcp_instance" {
  source                    = "./modules/gcp/compute"
  name                      = "source-test-instance"
  machine_type              = "e2-micro"
  zone                      = "${var.gcp_location}-a"
  metadata_startup_script   = file("${path.module}/scripts/user_data.sh")
  deletion_protection       = false
  allow_stopping_for_update = true
  image                     = "ubuntu-os-cloud/ubuntu-2004-focal-v20220712"
  network_interfaces = [
    {
      network    = module.source_vpc.vpc_id
      subnetwork = module.source_vpc.subnets[0].id
      access_configs = [
        {
          nat_ip = google_compute_address.gcp_vm_ip.address
        }
      ]
    }
  ]
  tags = ["gcp-instance"]
}