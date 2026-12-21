data "aws_ssm_parameter" "ecs_ami" {
  name = "/aws/service/ecs/optimized-ami/amazon-linux-2023/arm64/recommended/image_id"
}

resource "aws_ecs_cluster" "main" {
  name = "${var.name}-cluster"
  setting {
    name  = "containerInsights"
    value = "disabled" # cost
  }
}

# Node 0 = "db" node (EBS volume + Postgres). Others are web-only.
resource "aws_instance" "node" {
  count                  = var.node_count
  ami                    = data.aws_ssm_parameter.ecs_ami.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.nodes.id
  vpc_security_group_ids = [aws_security_group.nodes.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name

  metadata_options {
    http_tokens                 = "required" # IMDSv2
    http_put_response_hop_limit = 2          # containers need to reach IMDS for the task role fallback
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }

  user_data = templatefile("${path.module}/user-data.sh.tpl", {
    cluster_name = aws_ecs_cluster.main.name
    is_db_node   = count.index == 0
    bucket       = aws_s3_bucket.backups.bucket
    db_name      = var.db_name
    db_user      = var.db_user
  })

  tags = { Name = "${var.name}-node-${count.index}" }

  lifecycle {
    ignore_changes = [ami, user_data] # baseline for starters
  }
}

resource "aws_ebs_volume" "pgdata" {
  availability_zone = local.az_primary
  size              = var.pgdata_size_gb
  type              = "gp3"
  encrypted         = true
  tags              = { Name = "${var.name}-pgdata" }
  lifecycle { prevent_destroy = true }
}

resource "aws_volume_attachment" "pgdata" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.pgdata.id
  instance_id = aws_instance.node[0].id
}

resource "aws_cloudwatch_log_group" "web" {
  name              = "/ecs/${var.name}-web"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "postgres" {
  name              = "/ecs/${var.name}-postgres"
  retention_in_days = var.log_retention_days
}

locals {
  site_url = var.public_site_url != "" ? var.public_site_url : "https://${aws_cloudfront_distribution.main.domain_name}"
}

# ---------------- Postgres (pgvector), pinned to node 0 ----------------
resource "aws_ecs_task_definition" "postgres" {
  family                   = "${var.name}-postgres"
  requires_compatibilities = ["EC2"]
  network_mode             = "host"
  execution_role_arn       = aws_iam_role.task_execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  volume {
    name      = "pgdata"
    host_path = "/mnt/pgdata/data"
  }

  container_definitions = jsonencode([{
    name              = "postgres"
    image             = "pgvector/pgvector:pg16"
    essential         = true
    memoryReservation = 512
    portMappings      = [{ containerPort = 5432, hostPort = 5432 }]
    environment = [
      { name = "POSTGRES_DB", value = var.db_name },
      { name = "POSTGRES_USER", value = var.db_user },
    ]
    secrets     = [{ name = "POSTGRES_PASSWORD", valueFrom = aws_ssm_parameter.secret["db_password"].arn }]
    mountPoints = [{ sourceVolume = "pgdata", containerPath = "/var/lib/postgresql/data" }]
    healthCheck = {
      command  = ["CMD-SHELL", "pg_isready -U ${var.db_user} -d ${var.db_name}"]
      interval = 10
      timeout  = 5
      retries  = 5
    }
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.postgres.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "pg"
      }
    }
  }])
}

resource "aws_ecs_service" "postgres" {
  name                               = "${var.name}-postgres"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.postgres.arn
  desired_count                      = 1
  launch_type                        = "EC2"
  deployment_minimum_healthy_percent = 0 # single DB: stop-then-start, volume can't be shared
  deployment_maximum_percent         = 100

  placement_constraints {
    type       = "memberOf"
    expression = "attribute:fbt.role == db"
  }

  depends_on = [aws_volume_attachment.pgdata]
}

# ---------------- fbt-web ----------------
resource "aws_ecs_task_definition" "web" {
  family                   = "${var.name}-web"
  requires_compatibilities = ["EC2"]
  network_mode             = "host"
  execution_role_arn       = aws_iam_role.task_execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name              = "web"
    image             = "${aws_ecr_repository.web.repository_url}:${var.web_image_tag}"
    essential         = true
    memoryReservation = 384
    portMappings      = [{ containerPort = 4000, hostPort = 4000 }]
    environment = [
      { name = "NODE_ENV", value = "production" },
      { name = "PORT", value = "4000" },
      { name = "ORIGIN", value = local.site_url },
      { name = "PUBLIC_SITE_URL", value = local.site_url },
      { name = "AWS_REGION", value = var.region },
      { name = "SQS_QUEUE_URL", value = aws_sqs_queue.scrape.url },
      { name = "DB_HOST", value = aws_instance.node[0].private_ip },
      { name = "DB_NAME", value = var.db_name },
      { name = "DB_USER", value = var.db_user },
    ]
    secrets = [{ name = "DB_PASSWORD", valueFrom = aws_ssm_parameter.secret["db_password"].arn }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.web.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "web"
      }
    }
  }])
}

resource "aws_ecs_service" "web" {
  name            = "${var.name}-web"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.web.arn
  desired_count   = var.web_task_count
  launch_type     = "EC2"

  # Host networking: one task per node (port 4000 would collide otherwise)
  ordered_placement_strategy {
    type  = "spread"
    field = "instanceId"
  }
  placement_constraints {
    type = "distinctInstance"
  }

  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 100

  load_balancer {
    target_group_arn = aws_lb_target_group.web.arn
    container_name   = "web"
    container_port   = 4000
  }

  depends_on = [aws_lb_listener.http]
}
