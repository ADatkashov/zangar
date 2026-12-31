# Application Load Balancer: TLS, host and path routing, per-service health checks, per-client rate limits.
# It is the API gateway: services keep validating JWTs themselves. platform-core is internal and has no public
# route; feature-flags is public because Control reads it. Keycloak's admin console and master realm are not routed.

variable "name" { type = string }
variable "zone" { type = string }
variable "network_id" { type = string }
variable "subnet_id" { type = string }
variable "security_group_id" { type = string }
variable "domain" { type = string }
variable "certificate_id" {
  description = "Certificate Manager certificate for the public host names. Empty = plain HTTP (dev only)."
  type        = string
}
variable "routes" {
  description = "public service => host label, port, health path, target group, allowed and hidden path prefixes"
  type = map(object({
    host            = string
    port            = number
    health_path     = string
    target_group_id = string
    prefixes        = list(string)
    hidden_prefixes = optional(list(string), [])
  }))
}
variable "requests_per_second_per_ip" {
  type    = number
  default = 30
}

locals {
  tls = var.certificate_id != ""
}

resource "yandex_alb_backend_group" "this" {
  for_each = var.routes
  name     = "${var.name}-${each.key}"

  http_backend {
    name             = each.key
    port             = each.value.port
    weight           = 1
    target_group_ids = [each.value.target_group_id]
    # Encrypted up to the host; health checks then use TLS too. Yandex documents that the load balancer does not
    # validate backend certificates, so this stops eavesdropping, not an impostor inside the VPC.
    tls {
      sni = "app.zangar.internal"
    }
    healthcheck {
      interval            = "5s"
      timeout             = "3s"
      healthy_threshold   = 2
      unhealthy_threshold = 2
      http_healthcheck {
        path = each.value.health_path
      }
    }
  }
}

resource "yandex_alb_http_router" "this" {
  name = var.name
}

resource "yandex_alb_virtual_host" "this" {
  for_each       = var.routes
  name           = each.key
  http_router_id = yandex_alb_http_router.this.id
  authority      = ["${each.value.host}.${var.domain}"]

  rate_limit {
    requests_per_ip {
      per_second = var.requests_per_second_per_ip
    }
  }

  # Order matters: hidden prefixes are answered before the public ones are matched.
  dynamic "route" {
    for_each = each.value.hidden_prefixes
    content {
      name = "hidden-${route.key}"
      http_route {
        http_match {
          path {
            prefix = route.value
          }
        }
        direct_response_action {
          status = 404
        }
      }
    }
  }

  dynamic "route" {
    for_each = each.value.prefixes
    content {
      name = "public-${route.key}"
      http_route {
        http_match {
          path {
            prefix = route.value
          }
        }
        http_route_action {
          backend_group_id = yandex_alb_backend_group.this[each.key].id
          timeout          = "60s"
          upgrade_types    = ["websocket"]
        }
      }
    }
  }
}

resource "yandex_vpc_address" "this" {
  name = var.name
  external_ipv4_address {
    zone_id = var.zone
  }
}

resource "yandex_alb_load_balancer" "this" {
  name               = var.name
  network_id         = var.network_id
  security_group_ids = [var.security_group_id]

  allocation_policy {
    location {
      zone_id   = var.zone
      subnet_id = var.subnet_id
    }
  }

  listener {
    name = "http"
    endpoint {
      address {
        external_ipv4_address {
          address = yandex_vpc_address.this.external_ipv4_address[0].address
        }
      }
      ports = [80]
    }
    http {
      dynamic "redirects" {
        for_each = local.tls ? [1] : []
        content {
          http_to_https = true
        }
      }
      dynamic "handler" {
        for_each = local.tls ? [] : [1]
        content {
          http_router_id = yandex_alb_http_router.this.id
        }
      }
    }
  }

  dynamic "listener" {
    for_each = local.tls ? [1] : []
    content {
      name = "https"
      endpoint {
        address {
          external_ipv4_address {
            address = yandex_vpc_address.this.external_ipv4_address[0].address
          }
        }
        ports = [443]
      }
      tls {
        default_handler {
          certificate_ids = [var.certificate_id]
          http_handler {
            http_router_id = yandex_alb_http_router.this.id
          }
        }
      }
    }
  }
}

output "public_address" { value = yandex_vpc_address.this.external_ipv4_address[0].address }
