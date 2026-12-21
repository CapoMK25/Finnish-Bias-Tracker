variable "region" {
  description = "AWS region (Stockholm)"
  type        = string
  default     = "eu-north-1"
}

variable "name" {
  description = "Resource name prefix"
  type        = string
  default     = "fbt"
}

variable "instance_type" {
  description = "ECS worker node type (ARM64 Graviton, so container images must be linux/arm64)"
  type        = string
  default     = "t4g.small"
}

variable "node_count" {
  description = "Number of EC2 worker nodes (node 0 hosts Postgres and the EBS volume)"
  type        = number
  default     = 2
}

variable "pgdata_size_gb" {
  description = "Size of the gp3 EBS volume holding Postgres data"
  type        = number
  default     = 20
}

variable "web_task_count" {
  description = "Desired fbt-web tasks (spread across nodes)"
  type        = number
  default     = 2
}

variable "web_image_tag" {
  description = "Tag of the fbt-web image in ECR"
  type        = string
  default     = "latest"
}

variable "public_site_url" {
  description = "Public origin of the site (used by SvelteKit ORIGIN). Defaults to the CloudFront domain when empty."
  type        = string
  default     = ""
}

variable "bedrock_model_id" {
  description = "Bedrock model/inference profile the app may InvokeModel on (Mistral). Use * to allow all models."
  type        = string
  default     = "mistral.*"
}

variable "scrape_schedule" {
  description = "EventBridge schedule expression for scrape batches"
  type        = string
  default     = "rate(6 hours)"
}

variable "db_name" {
  type    = string
  default = "fbt"
}

variable "db_user" {
  type    = string
  default = "fbt"
}

variable "log_retention_days" {
  type    = number
  default = 14
}
