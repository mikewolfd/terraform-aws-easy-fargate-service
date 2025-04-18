resource "aws_route53_record" "dns" {
  for_each = var.hosted_zone_id != "" && length(var.service_fqdns) > 0 ? var.enable_load_balancer ? toset(var.service_fqdns) : [] : []
  zone_id = var.hosted_zone_id
  name    = each.value
  type    = "A"
  alias {
    name                   = var.use_cloudfront ? aws_cloudfront_distribution.distribution[0].domain_name : aws_lb.alb.0.dns_name
    evaluate_target_health = false
    zone_id                = var.use_cloudfront ? aws_cloudfront_distribution.distribution[0].hosted_zone_id : aws_lb.alb.0.zone_id
  }
  allow_overwrite = var.route53_allow_overwrite
}

resource "aws_route53_record" "dns_ipv6" {
  for_each = var.ipv6 && var.hosted_zone_id != "" && length(var.service_fqdns) > 0 ? var.enable_load_balancer ? toset(var.service_fqdns) : [] : []
  zone_id = var.hosted_zone_id
  name    = each.value
  type    = "AAAA"
  alias {
    name                   = var.use_cloudfront ? aws_cloudfront_distribution.distribution[0].domain_name : aws_lb.alb.0.dns_name
    evaluate_target_health = false
    zone_id                = var.use_cloudfront ? aws_cloudfront_distribution.distribution[0].hosted_zone_id : aws_lb.alb.0.zone_id
  }
  allow_overwrite = var.route53_allow_overwrite
}
