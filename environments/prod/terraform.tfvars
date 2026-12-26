# prod: the only environment in AWS. It is the former dev environment, turned
# into prod in place (README "Environments"): same hosts, network, buckets and
# data. It can still be destroyed in one step after an approval: no termination
# protection, no Object Lock, buckets deletable when not empty. For a long-lived
# prod, set deletion_protection = true, force_destroy_buckets = false and
# backup_lock_days > 0 (the lock needs a new backups bucket).
# The account is on the AWS Free plan: only free-tier eligible instance types
# launch (eu-north-1: t3.micro, t3.small, c7i-flex.large, m7i-flex.large,
# t4g.micro, t4g.small). Check with:
#   aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true
environment = "prod"
# Not "bmc-prod": renaming would recreate the buckets, roles and groups.
name_prefix        = "bmc-dev"
region             = "eu-north-1"
availability_zone  = "eu-north-1a"
vpc_cidr           = "10.10.0.0/16"
edge_instance_type = "t3.micro"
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
