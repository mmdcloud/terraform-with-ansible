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

module "aws_instance_sg" {
  source = "./modules/aws/security-groups"
  name   = "aws-instance-sg"
  vpc_id = module.aws_vpc.vpc_id
  ingress_rules = [
    {
      description     = "Allow SSH From anywhere"
      from_port       = 22
      to_port         = 22
      protocol        = "tcp"
      security_groups = []
      cidr_blocks     = ["0.0.0.0/0"]
    }
  ]
  egress_rules = [
    {
      description = "Allow all outbound traffic"
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      cidr_blocks = ["0.0.0.0/0"]
    }
  ]
  tags = {
    Name = "aws-instance-sg"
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
  source = "./modules/aws/ec2"
  count  = var.aws_instance_count

  name                        = "destination-test-instance-${count.index}"
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t2.micro"
  associate_public_ip_address = true
  key_name                    = data.aws_key_pair.key_pair.key_name
  subnet_id                   = module.aws_vpc.public_subnets[count.index % length(module.aws_vpc.public_subnets)]
  security_groups             = [module.aws_instance_sg.id]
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
      name                     = "gcp-subnet"
      private_ip_google_access = true
      purpose                  = "PRIVATE"
      region                   = var.gcp_location
      role                     = "ACTIVE"
    }
  ]
  firewall_data = [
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
    }
  ]
}

resource "google_compute_address" "gcp_vm_ip" {
  count = var.gcp_instance_count
  name  = "gcp-vm-public-ip-${count.index}"
}

module "gcp_instance" {
  source = "./modules/gcp/compute"
  count  = var.gcp_instance_count

  name                      = "source-test-instance-${count.index}"
  machine_type              = "e2-micro"
  zone                      = "${var.gcp_location}-a"
  metadata_startup_script   = file("${path.module}/scripts/user_data.sh")
  deletion_protection       = false
  allow_stopping_for_update = true
  image                     = "ubuntu-os-cloud/ubuntu-2004-focal-v20220712"
  network_interfaces = [
    {
      network    = module.gcp_vpc.vpc_id
      subnetwork = module.gcp_vpc.subnets[0].id
      access_configs = [
        {
          nat_ip = google_compute_address.gcp_vm_ip[count.index].address
        }
      ]
    }
  ]
  tags = ["gcp-instance"]
}