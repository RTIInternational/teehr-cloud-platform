# Platform alerts. Email subscriptions are added by hand (README), so addresses stay out of this
# public repo; each subscriber confirms from the email AWS sends.
resource "aws_sns_topic" "alerts" {
  name = "${local.cluster_name}-alerts"
  tags = local.tags
}

# Traffic through the NAT gateway, which charges per GB. Most traffic should skip it: S3 through the gateway
# endpoint, and destinations with IPv6 through the egress-only gateway (#36). A breach usually means a client
# fell back to IPv4, e.g. an image without /etc/gai.conf (#45).
locals {
  nat_traffic_alarms = {
    hourly = { period = 3600, threshold_gb = var.nat_alarm_hourly_gb }
    daily  = { period = 86400, threshold_gb = var.nat_alarm_daily_gb }
  }
}

resource "aws_cloudwatch_metric_alarm" "nat_traffic" {
  for_each = local.nat_traffic_alarms

  alarm_name          = "${local.cluster_name}-nat-traffic-${each.key}"
  alarm_description   = "NAT gateway traffic over ${each.value.threshold_gb} GB per ${each.key == "hourly" ? "hour" : "day"}: check which pods send IPv4 traffic to the internet."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = each.value.threshold_gb * 1e9
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  tags                = local.tags

  metric_query {
    id          = "total"
    expression  = "bytes_in + bytes_out"
    label       = "NAT gateway bytes"
    return_data = true
  }

  dynamic "metric_query" {
    for_each = { bytes_in = "BytesInFromDestination", bytes_out = "BytesOutToDestination" }
    content {
      id = metric_query.key
      metric {
        namespace   = "AWS/NATGateway"
        metric_name = metric_query.value
        period      = each.value.period
        stat        = "Sum"
        # single_nat_gateway in vpc.tf
        dimensions = { NatGatewayId = one(module.vpc.natgw_ids) }
      }
    }
  }
}
