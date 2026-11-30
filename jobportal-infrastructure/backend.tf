terraform {
  backend "s3" {
    bucket       = "cloudbinary-dev-jobportal-tfstate-2026"
    key          = "dev/layer-2/jobportal/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    #use_lockfile = true
    profile = "svc-iac-demo"
  }
}