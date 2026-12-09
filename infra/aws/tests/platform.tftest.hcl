# Plan-level checks with a mocked AWS provider: nothing is created and no credentials are needed.
# Run: terraform init -backend=false && terraform test

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
}

mock_provider "random" {}

variables {
  vpc_id             = "vpc-0123456789abcdef0"
  public_subnet_ids  = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
  private_subnet_ids = ["subnet-0bbbbbbbbbbbbbbb1", "subnet-0bbbbbbbbbbbbbbb2"]
  allowed_cidrs      = ["203.0.113.10/32"]
  core_image         = "example.invalid/core:test"
  edge_image         = "example.invalid/edge:test"
  ops_agent_image    = "example.invalid/ops-agent:test"
  oidc_issuer        = "https://idp.example/realms/platform"
  oidc_jwk_set_uri   = "https://idp.example/realms/platform/protocol/openid-connect/certs"
  github_repository  = "example-org/example-repo"
}

run "defaults_are_arm64_idle_300_postgres_17" {
  command = plan

  assert {
    condition     = var.region == "ap-southeast-2"
    error_message = "The default region is Sydney."
  }

  assert {
    condition     = aws_ecs_task_definition.api.runtime_platform[0].cpu_architecture == "ARM64"
    error_message = "Fargate tasks default to ARM64."
  }

  assert {
    condition     = aws_ecs_task_definition.worker.runtime_platform[0].cpu_architecture == "ARM64"
    error_message = "The worker also runs on ARM64."
  }

  assert {
    condition     = aws_lb.edge.idle_timeout == 300
    error_message = "Streaming answers need a 300 s load balancer idle timeout."
  }

  assert {
    condition     = aws_db_instance.db.engine_version == "17"
    error_message = "The database is PostgreSQL 17."
  }

  assert {
    condition     = aws_db_instance.db.skip_final_snapshot == true && aws_db_instance.db.deletion_protection == false
    error_message = "By default the stack must be destroyable."
  }
}

run "keeping_data_blocks_destroy" {
  command = plan

  variables {
    keep_data_on_destroy = true
  }

  assert {
    condition     = aws_db_instance.db.deletion_protection == true && aws_db_instance.db.skip_final_snapshot == false
    error_message = "keep_data_on_destroy must protect the database and keep a final snapshot."
  }
}

run "x86_is_selectable" {
  command = plan

  variables {
    cpu_architecture = "X86_64"
  }

  assert {
    condition     = aws_ecs_task_definition.api.runtime_platform[0].cpu_architecture == "X86_64"
    error_message = "X86_64 must be selectable."
  }
}
