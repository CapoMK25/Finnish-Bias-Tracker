resource "aws_sqs_queue" "scrape_dlq" {
  name                      = "${var.name}-scrape-dlq"
  message_retention_seconds = 1209600
  sqs_managed_sse_enabled   = true
}

resource "aws_sqs_queue" "scrape" {
  name                       = "${var.name}-scrape"
  visibility_timeout_seconds = 900
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.scrape_dlq.arn
    maxReceiveCount     = 3
  })
}

resource "aws_cloudwatch_event_rule" "scrape" {
  name                = "${var.name}-scrape-schedule"
  schedule_expression = var.scrape_schedule
}

resource "aws_cloudwatch_event_target" "scrape" {
  rule  = aws_cloudwatch_event_rule.scrape.name
  arn   = aws_sqs_queue.scrape.arn
  input = jsonencode({ job = "scrape-batch" })
}

data "aws_iam_policy_document" "scrape_queue" {
  statement {
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.scrape.arn]
    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }
    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [aws_cloudwatch_event_rule.scrape.arn]
    }
  }
}

resource "aws_sqs_queue_policy" "scrape" {
  queue_url = aws_sqs_queue.scrape.id
  policy    = data.aws_iam_policy_document.scrape_queue.json
}
