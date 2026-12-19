# prod: a short-lived showcase of promotion, built from the same modules and
# images as dev. It differs from dev only where the difference shows
# something (its own network range, longer backup retention). Like dev it can
# be destroyed in one step: no termination protection, no Object Lock, buckets
# deletable when not empty. For a long-lived prod, set deletion_protection =
# true, force_destroy_buckets = false and backup_lock_days > 0 (the lock needs
# a new backups bucket).
# Same AWS Free plan limits as dev: only free-tier eligible instance types.
environment        = "prod"
region             = "eu-north-1"
availability_zone  = "eu-north-1a"
vpc_cidr           = "10.20.0.0/16"
edge_instance_type = "t3.micro"
# Same images as dev.
# al2023-ami-2023.12.20261120.0-kernel-6.18-x86_64 (Amazon, built 2026-11-20)
edge_ami_id       = "ami-083dedce92603a2ad"
app_enabled       = true
app_instance_type = "m7i-flex.large"
# al2023-ami-2023.12.20261120.0-kernel-6.18-x86_64 (Amazon, built 2026-11-20)
app_ami_id               = "ami-083dedce92603a2ad"
monitoring_enabled       = true
monitoring_instance_type = "t3.small"
# al2023-ami-2023.12.20261120.0-kernel-6.18-x86_64 (Amazon, built 2026-11-20)
monitoring_ami_id      = "ami-083dedce92603a2ad"
database_enabled       = true
databases              = ["issue", "dispatch", "notification", "keycloak"]
database_ami_version   = "*"
database_instance_type = "t3.small"
database_volume_size   = 10
deletion_protection    = false
backup_retention_days  = 30
backup_lock_days       = 0
force_destroy_buckets  = true
