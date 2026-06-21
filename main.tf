terraform {
  required_version = "<= 1.15.2"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, <= 7.0"
    }
  }
}

provider "aws" {
  region  = "us-east-1"
  profile = "default"
}

data "aws_account_primary_contact" "name" {}

data "aws_instance" "foo" {
  filter {
    name   = "tag:Name"
    values = ["my_instance-1"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running"]
  }
  depends_on = [ aws_instance.my_instance ]
}

data "local_file" "read" {
  filename = "./hello.txt"
}

output "path_module" {
  value = data.local_file.read.content // need to start with data.
}



variable "instance_name" {
  description = "The name of the EC2 instances"
  type        = list(string)
  default     = ["my_instance-1", "my_instance-2", "my_instance-3"]
}

variable "keyvalue" {
  description = "value of the key"
  type        = map(string)
  default = {
    "name"    = "komal"
    "surname" = "suthar"
  }
}

variable "env" {
  default     = "dev" // Default static value of the variable
  type        = string
  description = "environment variable"
}

locals {
  default = {
    creation_time = "date is ${timestamp()}" // Dynamic variable
    description   = "The instance type is"
  }
  type = "string"
}

variable "ingress_ports" {
  description = "List of ports to open in the security group"
  type        = list(number)
  default     = [80, 443, 22, 80, 8080]
  // type        = set(number)           To avoid duplicate values and automatically remove the duplicate values
  // default     = [80, 443, 22, 80]
}

resource "aws_instance" "my_instance" {
  ami = "ami-0521cb2d60cfbb1a6"
  lifecycle {
    //ignore_changes = [ tags ]
    //create_before_destroy = true
    //prevent_destroy = true
    replace_triggered_by = [ aws_security_group.my_sg ]
    precondition {
      condition = var.env != "prod" && var.subnet_id == "subnet-0be7ca24c99305dbf"
      error_message = "Environment must be prod and subnet must be subnet-0be7ca24c99305dbf"
    }
    postcondition {
      condition = var.env == "dev" && var.subnet_id == "subnet-0be7ca24c99305dbf"
      error_message = "Environment must be prod and subnet must be subnet-0be7ca24c99305dbf"
    }
  }
  // Using equal, not equal and AND operator to get the instance type based on the environment
  instance_type = var.env != "prod" && var.subnet_id == "subnet-0be7ca24c99305dbf" ? "t2.micro" : "t2.small" // We can also use the condition to get the instance type based on the environment
  subnet_id     = var.subnet_id
  count         = length(var.instance_name)
  // Also be written as count = 2
  // Also be written as count = elements(var.instance_name, count.index)
  vpc_security_group_ids = [aws_security_group.my_sg.id]       // reference the security group id
  tags = {
    Name      = var.instance_name[count.index]                             // When we use count, we can use the index to get the name of the instance from the list
    Surname   = var.keyvalue["surname"]                                    // When we use map, we can use the key to get the value of the key
 // Whoareyou = " ${local.default["creation_time"]} and the name is komal" // Start with local and This will be not shown while runnning plan and apply but will be shown while running destroy
  }
}

resource "aws_security_group" "my_sg" {
  name = "my_security_group"
  vpc_id = "vpc-0a068ad67cff0d403"

  dynamic "ingress" {
    for_each = var.ingress_ports        // Converts the list to a set datatype automatically even if i provide a list
    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }
}




output "keyvalue" {
  value = var.keyvalue["name"]
}


variable "db_password" {
  description = "The password for the database"
  type        = string
  sensitive   = true
  validation {
    condition = length(var.db_password) > 8 && length(var.db_password) < 16
    //condition = length(var.db_password) <= 12
    error_message = "Password must be between 8 and 16 characters"
  }
}

check "website_check" {
  data "http" "website" {
    url = "https://www.google.com"
  }
  assert {
    condition     = data.http.website.status_code == 200
    error_message = "Website is not reachable"
  }
}
