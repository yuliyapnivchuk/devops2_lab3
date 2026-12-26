resource "aws_s3_bucket" "lab3_bucket" {
  bucket        = "lab3-765765"
  force_destroy = true
}

resource "aws_sns_topic" "sns_topic" {
  name = "sns-topic"
}

resource "aws_sns_topic_subscription" "email_subscription" {
  topic_arn = aws_sns_topic.sns_topic.arn
  protocol  = "email"
  endpoint  = var.email
}

resource "aws_lambda_function" "lambda_lab3" {
  function_name = "lambda_function_lab3"
  role          = aws_iam_role.lambda_role.arn
  handler       = "lambda_code.lambda_handler"
  runtime       = "python3.12"
  filename      = "lambda_code.zip"
  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.sns_topic.arn
    }
  }

  depends_on = [aws_iam_role_policy_attachment.lambda_sns_attachment, aws_iam_role_policy_attachment.lambda_s3_attachment]
}

resource "aws_lambda_permission" "s3_invoke_permission" {
  statement_id  = "AllowExecutionFromS3"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.lambda_lab3.arn
  principal     = "s3.amazonaws.com"
  
  source_arn = aws_s3_bucket.lab3_bucket.arn
}

resource "aws_s3_bucket_notification" "lambda_notification" {
  bucket = aws_s3_bucket.lab3_bucket.id
  
  lambda_function {
    lambda_function_arn = aws_lambda_function.lambda_lab3.arn
    events              = ["s3:ObjectCreated:*"]
  }
}

resource "aws_lambda_function_event_invoke_config" "lambda_destination" {
  function_name = aws_lambda_function.lambda_lab3.function_name
  destination_config {
    on_success {
      destination = aws_sns_topic.sns_topic.arn
    }
  }
}

resource "aws_iam_role" "lambda_role" {
  name = "lab3-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_policy" "sns_topic_execution_policy" {
  name = "LambdaSNSTopicDestinationExecutionRole"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sns:Publish"
        Resource = aws_sns_topic.sns_topic.arn
      }
    ]
  })
}

resource "aws_iam_policy" "lambda_s3_logs_policy" {
  name = "LambdaS3TriggerPolicy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
                "logs:PutLogEvents",
                "logs:CreateLogGroup",
                "logs:CreateLogStream"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }, 
      {
        Effect = "Allow"
        Action = [
                "s3:GetObject"
        ]
        Resource = aws_s3_bucket.lab3_bucket.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_sns_attachment" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.sns_topic_execution_policy.arn
}

resource "aws_iam_role_policy_attachment" "lambda_s3_attachment" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.lambda_s3_logs_policy.arn
}

