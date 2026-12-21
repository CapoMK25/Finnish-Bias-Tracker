output "site_url" {
  description = "Public URL (CloudFront)"
  value       = "https://${aws_cloudfront_distribution.main.domain_name}"
}

output "ecr_web_repository_url" {
  value = aws_ecr_repository.web.repository_url
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "node_instance_ids" {
  description = "Shell in with: aws ssm start-session --target <id>"
  value       = aws_instance.node[*].id
}

output "backup_bucket" {
  value = aws_s3_bucket.backups.bucket
}

output "scrape_queue_url" {
  value = aws_sqs_queue.scrape.url
}
