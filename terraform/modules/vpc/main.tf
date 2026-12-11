# Ask AWS which AZs (data centres) exist in this region
data "aws_availability_zones" "available" {
  state = "available"
}

# The network itself: 10.0.0.0/16 = 65,536 private IPs
resource "aws_vpc" "this" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.name}-vpc" }
}

# Internet Gateway = the VPC's door to the internet
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-igw" }
}

# 2 public subnets in 2 different AZs. An ALB REQUIRES at least 2 AZs (high availability).
# cidrsubnet("10.0.0.0/16", 8, 0) = 10.0.0.0/24, (.., 8, 1) = 10.0.1.0/24
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = { Name = "${var.name}-public-${count.index + 1}" }
}

# Route table: "anything not inside the VPC (0.0.0.0/0) -> go out the internet gateway"
# That route is what makes a subnet "public".
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = { Name = "${var.name}-public-rt" }
}

# Attach the route table to both subnets
resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# No private subnets / NAT gateway on purpose: a NAT gateway costs ~$35+/month even idle.
# Tasks get a public IP to pull from ECR, but their security group only accepts the ALB.
