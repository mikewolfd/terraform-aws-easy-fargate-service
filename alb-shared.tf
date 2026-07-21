# Shared-ALB mode (create_alb = false): instead of provisioning a dedicated
# ALB, the service's target group is attached to an existing ALB's HTTPS
# listener via a host-header rule matching the service FQDN. DNS aliases the
# existing ALB, resolved from the listener ARN.

data "aws_lb_listener" "shared" {
  count = local.attach_shared_alb ? 1 : 0
  arn   = var.existing_https_listener_arn
}

data "aws_lb" "shared" {
  count = local.attach_shared_alb ? 1 : 0
  arn   = data.aws_lb_listener.shared[0].load_balancer_arn
}

locals {
  # DNS name / zone id of whichever ALB fronts this service (owned or shared).
  effective_alb_dns_name = local.attach_shared_alb ? data.aws_lb.shared[0].dns_name : local.create_alb ? aws_lb.alb.0.dns_name : null
  effective_alb_zone_id  = local.attach_shared_alb ? data.aws_lb.shared[0].zone_id : local.create_alb ? aws_lb.alb.0.zone_id : null
}

resource "aws_lb_listener_rule" "shared_alb" {
  count        = local.attach_shared_alb ? 1 : 0
  listener_arn = var.existing_https_listener_arn
  priority     = var.existing_listener_rule_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.alb.0.arn
  }

  condition {
    host_header {
      values = [var.service_fqdn]
    }
  }
}
