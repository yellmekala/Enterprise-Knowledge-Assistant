resource "aws_security_group" "alb" {
  description = "Load balancer: HTTPS from the allowed CIDRs"
  name_prefix = "${var.name}-alb-"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "alb_in" {
  description       = "Clients from the allowed CIDRs"
  for_each          = toset(var.allowed_cidrs)
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = each.value
  from_port         = var.certificate_arn == "" ? 80 : 443
  to_port           = var.certificate_arn == "" ? 80 : 443
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_tasks" {
  description                  = "To the edge and its management port"
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.tasks.id
  from_port                    = 8080
  to_port                      = 8081
  ip_protocol                  = "tcp"
}

resource "aws_security_group" "tasks" {
  description = "Fargate tasks: reachable from the load balancer and the ops agent only"
  name_prefix = "${var.name}-tasks-"
  vpc_id      = var.vpc_id
}

# Only the load balancer reaches the edge (8080) and its health check (8081).
resource "aws_vpc_security_group_ingress_rule" "tasks_from_alb" {
  description                  = "From the load balancer"
  security_group_id            = aws_security_group.tasks.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8080
  to_port                      = 8081
  ip_protocol                  = "tcp"
}

# Outbound: Bedrock, the identity provider's key set, the embedding model download, the database.
resource "aws_vpc_security_group_egress_rule" "tasks_out" {
  description       = "Bedrock, identity provider, model download, database"
  security_group_id = aws_security_group.tasks.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_lb" "edge" {
  #checkov:skip=CKV_AWS_91:Demo: access logs need an S3 bucket and policy
  #checkov:skip=CKV_AWS_150:Deletion protection would block terraform destroy of the demo
  #checkov:skip=CKV2_AWS_20:HTTPS is used when certificate_arn is set; the HTTP listener only exists for an HTTPS-less short demo
  #checkov:skip=CKV2_AWS_76:WAF is attached in waf.tf with KnownBadInputs, which covers Log4j; the check looks for the older dedicated rule group
  name               = "${var.name}-edge"
  load_balancer_type = "application"
  subnets            = var.public_subnet_ids
  security_groups    = [aws_security_group.alb.id]
  # The chat answer is streamed and can be silent between chunks, so a long idle timeout is needed.
  idle_timeout = var.idle_timeout_seconds
  # Refuse malformed headers instead of passing them to the edge.
  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "edge" {
  #checkov:skip=CKV_AWS_378:Traffic from the load balancer to the task stays inside the VPC; TLS ends at the load balancer
  name        = "${var.name}-edge"
  port        = 8080
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id

  health_check {
    port    = "8081"
    path    = "/actuator/health/liveness"
    matcher = "200"
  }
}

resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2:Plain HTTP only when no certificate_arn is set (short demo); with a certificate this listener is not created
  #checkov:skip=CKV_AWS_103:Same: HTTP listener exists only without a certificate
  count             = var.certificate_arn == "" ? 1 : 0
  load_balancer_arn = aws_lb.edge.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.edge.arn
  }
}

resource "aws_lb_listener" "https" {
  count             = var.certificate_arn == "" ? 0 : 1
  load_balancer_arn = aws_lb.edge.arn
  port              = 443
  protocol          = "HTTPS"
  certificate_arn   = var.certificate_arn
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.edge.arn
  }
}
