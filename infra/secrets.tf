# Parameters are created with a placeholder; set real values out-of-band:
#   aws ssm put-parameter --name /fbt/db_password --type SecureString --overwrite --value '...'
# Terraform never overwrites them afterwards (ignore_changes).
locals {
  secret_names = ["db_password"]
}

resource "aws_ssm_parameter" "secret" {
  for_each = toset(local.secret_names)
  name     = "/${var.name}/${each.key}"
  type     = "SecureString"
  value    = "CHANGE_ME"
  lifecycle { ignore_changes = [value] }
}
