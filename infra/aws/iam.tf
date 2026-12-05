data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# Pulls images, writes logs and reads the two secrets at start-up.
resource "aws_iam_role" "execution" {
  name_prefix        = "${var.name}-exec-"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "read_secrets" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.database_url.arn, aws_secretsmanager_secret.pseudonym.arn, aws_secretsmanager_secret.cache_url.arn]
  }
}

resource "aws_iam_role_policy" "execution_secrets" {
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.read_secrets.json
}

# What the application itself may do: use its own bucket and call Bedrock models. No access keys
# are stored anywhere: the SDK picks these credentials up from the task.
resource "aws_iam_role" "task" {
  name_prefix        = "${var.name}-task-"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

locals {
  bedrock_profile_prefixes = ["apac.", "us.", "eu.", "us-gov.", "jp.", "au.", "ca.", "global."]
  bedrock_is_profile       = anytrue([for p in local.bedrock_profile_prefixes : startswith(var.chat_model, p)])
  bedrock_base_model       = local.bedrock_is_profile ? join(".", slice(split(".", var.chat_model), 1, length(split(".", var.chat_model)))) : var.chat_model
  bedrock_account_id       = data.aws_caller_identity.current.account_id

  bedrock_resources = local.bedrock_is_profile ? concat(
    ["arn:${data.aws_partition.current.partition}:bedrock:${var.region}:${local.bedrock_account_id}:inference-profile/${var.chat_model}"],
    [for r in var.bedrock_foundation_regions : "arn:${data.aws_partition.current.partition}:bedrock:${r}::foundation-model/${local.bedrock_base_model}"],
    ) : [
    "arn:${data.aws_partition.current.partition}:bedrock:*::foundation-model/${var.chat_model}",
  ]
}

data "aws_iam_policy_document" "task" {
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.files.arn}/*"]
  }

  # Only the configured chat model. An inference profile id (apac.amazon.nova-lite-v1:0) is a
  # geography prefix plus the base model id: allow the profile in this account and region, and the
  # base model in the regions the profile may route to. A plain model id allows just that model.
  statement {
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = local.bedrock_resources
  }
}

resource "aws_iam_role_policy" "task" {
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.task.json
}
