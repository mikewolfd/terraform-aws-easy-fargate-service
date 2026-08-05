resource "aws_ecs_service" "fargate" {
  # aws_lb_listener_rule.shared_alb: in shared-ALB mode, ECS rejects a service
  # whose target group is not yet associated with a load balancer.
  depends_on                         = [aws_lb.alb.0, aws_lb_target_group.alb.0, aws_lb_listener_rule.shared_alb]
  name                               = var.family
  cluster                            = "arn:aws:ecs:${local.region}:${local.account_id}:cluster/${var.cluster_name}"
  task_definition                    = aws_ecs_task_definition.fargate.arn
  desired_count                      = var.desired_capacity
  deployment_maximum_percent         = var.deployment_maximum_percent
  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  # AWS resolves "LATEST" and reports the concrete version back (1.4.0), so
  # leaving this un-ignored produces a diff that flips direction every plan
  # and never converges. They are the same platform; the noise is the only
  # real cost -- and a plan that is never clean is how genuine drift hides.
  platform_version                  = var.platform_version
  launch_type                       = length(var.capacity_provider_strategy) == 0 ? "FARGATE" : null
  health_check_grace_period_seconds = var.enable_load_balancer ? 10 : null
  enable_execute_command            = var.enable_execute_command
  force_new_deployment              = true
  tags                              = var.tags_ecs_service_enabled ? merge(var.tags, var.tags_ecs, var.tags_ecs_service) : null
  wait_for_steady_state             = var.wait_for_steady_state

  dynamic "capacity_provider_strategy" {
    for_each = var.capacity_provider_strategy
    content {
      capacity_provider = capacity_provider_strategy.value.capacity_provider
      weight            = capacity_provider_strategy.value.weight
      base              = capacity_provider_strategy.value.base
    }
  }

  # Deployment Rollbacks
  dynamic "deployment_circuit_breaker" {
    for_each = var.enable_deployment_rollbacks ? ["enabled"] : []
    content {
      enable   = true
      rollback = true
    }
  }

  lifecycle {
    # Terraform owns the task-definition template, while the release workflow
    # owns the active digest-pinned revision. Ignoring the service pointer keeps
    # a later infrastructure apply from moving a running service back to the
    # mutable image alias recorded in Terraform's template.
    # platform_version: AWS resolves "LATEST" and reports back the concrete
    # version, so the diff flips direction on every plan and never converges.
    # Same platform either way -- and a plan that is never clean is how real
    # drift hides (see the 2026-07-22 prod incident).
    ignore_changes = [desired_count, platform_version, task_definition]
  }

  dynamic "load_balancer" {
    for_each = var.enable_load_balancer ? [1] : []
    content {
      target_group_arn = aws_lb_target_group.alb.0.arn
      container_name   = local.container_definitions_with_defaults[0].name
      container_port   = var.container_port
    }
  }

  network_configuration {
    subnets          = local.private_subnet_ids_provided ? var.private_subnet_ids : local.public_subnet_ids_provided ? var.public_subnet_ids : data.aws_subnets.default[0].ids
    security_groups  = setunion([aws_security_group.fargate.id], var.security_group_ids)
    assign_public_ip = !local.private_subnet_ids_provided
  }
}
