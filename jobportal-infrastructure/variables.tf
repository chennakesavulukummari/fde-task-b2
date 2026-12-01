variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "application" {
  type    = string
  default = "jobportal"
}

variable "layer1_state_bucket" {
  type    = string
  default = "cloudbinary-dev-jobportal-tfstate-2026"
}

variable "layer1_state_key" {
  type    = string
  default = "dev/layer-1/terraform.tfstate"
}

variable "ui_instance_type" {
  type    = string
  default = "t3.small"
}

variable "api_instance_type" {
  type    = string
  default = "t3.small"
}

variable "ui_min_size" {
  type    = number
  default = 2
}

variable "ui_desired_capacity" {
  type    = number
  default = 2
}

variable "ui_max_size" {
  type    = number
  default = 4
}

variable "api_min_size" {
  type    = number
  default = 2
}

variable "api_desired_capacity" {
  type    = number
  default = 2
}

variable "api_max_size" {
  type    = number
  default = 4
}

variable "db_name" {
  type    = string
  default = "jobportal"
}

variable "db_username" {
  type    = string
  default = "jobportaladmin"
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "db_allocated_storage" {
  type    = number
  default = 20
}

variable "db_multi_az" {
  description = "Enable Multi-AZ RDS deployment"
  type        = bool
  default     = false
}

variable "image_id" {
  description = "AMI ID for the EC2 instances"
  type        = string
  default     = "ami-02fffd5f990bcc920" # Ubuntu Server 26.04 LTS (HVM),EBS General Purpose (SSD) Volume Type. Support available from Canonical (http://www.ubuntu.com/cloud/services).
}