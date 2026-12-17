terraform {
  backend "s3" {
    key          = "terraform-vpc-lab/terraform.tfstate"
    region       = "sa-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
