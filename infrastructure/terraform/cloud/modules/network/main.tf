# One VPC per environment. kz1 has a single availability zone (kz1-a), so there is one subnet per tier.
# Only the load balancer and the optional bastion have public addresses; app and data tiers leave through NAT.

variable "name" { type = string }
variable "zone" { type = string }
variable "cidr_prefix" {
  description = "First two octets of the environment's address space, e.g. 10.20"
  type        = string
  validation {
    condition     = can(regex("^10\\.[0-9]{1,3}$", var.cidr_prefix))
    error_message = "cidr_prefix must look like 10.N."
  }
}
variable "service_ports" {
  description = "Host ports the load balancer may reach on app hosts (infrastructure/deploy/services.conf)."
  type        = list(number)
}
variable "admin_cidrs" {
  description = "Networks allowed to reach the bastion over SSH. Empty = no bastion rule at all."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for c in var.admin_cidrs : can(cidrhost(c, 0)) && tonumber(split("/", c)[1]) >= 24])
    error_message = "admin_cidrs must be /24 or narrower; SSH is never open to the internet."
  }
}

locals {
  cidr = {
    public = "${var.cidr_prefix}.0.0/24"
    app    = "${var.cidr_prefix}.1.0/24"
    data   = "${var.cidr_prefix}.2.0/24"
  }
}

resource "yandex_vpc_network" "this" {
  name = var.name
}

resource "yandex_vpc_gateway" "nat" {
  name = "${var.name}-nat"
  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "egress" {
  name       = "${var.name}-egress"
  network_id = yandex_vpc_network.this.id
  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}

resource "yandex_vpc_subnet" "this" {
  for_each       = local.cidr
  name           = "${var.name}-${each.key}"
  zone           = var.zone
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = [each.value]
  route_table_id = each.key == "app" ? yandex_vpc_route_table.egress.id : null
}

resource "yandex_vpc_security_group" "edge" {
  name       = "${var.name}-edge"
  network_id = yandex_vpc_network.this.id

  ingress {
    description    = "public HTTP (redirected to HTTPS) and HTTPS"
    protocol       = "TCP"
    from_port      = 80
    to_port        = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description       = "load balancer node health checks"
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }
  egress {
    protocol       = "TCP"
    from_port      = 1024
    to_port        = 65535
    v4_cidr_blocks = [local.cidr.app]
  }
}

resource "yandex_vpc_security_group" "bastion" {
  name       = "${var.name}-bastion"
  network_id = yandex_vpc_network.this.id

  dynamic "ingress" {
    for_each = length(var.admin_cidrs) > 0 ? [1] : []
    content {
      protocol       = "TCP"
      port           = 22
      v4_cidr_blocks = var.admin_cidrs
    }
  }
  egress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = [local.cidr.app]
  }
}

resource "yandex_vpc_security_group" "monitoring" {
  name       = "${var.name}-monitoring"
  network_id = yandex_vpc_network.this.id

  # Grafana listens on the host's loopback only: operators reach it through an SSH tunnel via the bastion.
  ingress {
    protocol          = "TCP"
    port              = 22
    security_group_id = yandex_vpc_security_group.bastion.id
  }
  ingress {
    description    = "traces and logs from the app hosts (TLS)"
    protocol       = "TCP"
    port           = 4318
    v4_cidr_blocks = [local.cidr.app]
  }
  dynamic "egress" {
    for_each = toset([for p in concat(var.service_ports, [9100]) : tostring(p)])
    content {
      description    = "scrape app and identity hosts"
      protocol       = "TCP"
      port           = tonumber(egress.value)
      v4_cidr_blocks = [local.cidr.app]
    }
  }
  egress {
    description    = "name resolution"
    protocol       = "UDP"
    port           = 53
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "time synchronisation"
    protocol       = "UDP"
    port           = 123
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "images, cloud API, secrets and alert notifications through NAT"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "Ubuntu package mirrors"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "app" {
  name       = "${var.name}-app"
  network_id = yandex_vpc_network.this.id

  ingress {
    description       = "Keycloak cluster failure detection"
    protocol          = "TCP"
    port              = 57800
    predefined_target = "self_security_group"
  }
  dynamic "ingress" {
    for_each = toset([for p in var.service_ports : tostring(p)])
    content {
      description       = "from the load balancer"
      protocol          = "TCP"
      port              = tonumber(ingress.value)
      security_group_id = yandex_vpc_security_group.edge.id
    }
  }
  dynamic "ingress" {
    for_each = toset([for p in concat(var.service_ports, [9100]) : tostring(p)])
    content {
      description       = "metrics scrape from the monitoring host"
      protocol          = "TCP"
      port              = tonumber(ingress.value)
      security_group_id = yandex_vpc_security_group.monitoring.id
    }
  }
  ingress {
    description       = "instance group health checks"
    protocol          = "TCP"
    port              = 22
    predefined_target = "loadbalancer_healthchecks"
  }
  ingress {
    protocol          = "TCP"
    port              = 22
    security_group_id = yandex_vpc_security_group.bastion.id
  }
  ingress {
    description       = "Keycloak cluster transport between identity hosts"
    protocol          = "TCP"
    port              = 7800
    predefined_target = "self_security_group"
  }
  egress {
    description       = "Keycloak cluster failure detection"
    protocol          = "TCP"
    port              = 57800
    predefined_target = "self_security_group"
  }
  egress {
    protocol          = "TCP"
    port              = 7800
    predefined_target = "self_security_group"
  }
  egress {
    description    = "name resolution"
    protocol       = "UDP"
    port           = 53
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "time synchronisation"
    protocol       = "UDP"
    port           = 123
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description       = "traces and logs to the monitoring host"
    protocol          = "TCP"
    port              = 4318
    security_group_id = yandex_vpc_security_group.monitoring.id
  }
  egress {
    description    = "registry, secrets, SMS and push providers through NAT"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "Ubuntu package mirrors"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "managed PostgreSQL pooler"
    protocol       = "TCP"
    port           = 6432
    v4_cidr_blocks = [local.cidr.data]
  }
}

resource "yandex_vpc_security_group" "db" {
  name       = "${var.name}-db"
  network_id = yandex_vpc_network.this.id

  ingress {
    protocol          = "TCP"
    port              = 6432
    security_group_id = yandex_vpc_security_group.app.id
  }
}

output "network_id" { value = yandex_vpc_network.this.id }
output "subnet_ids" { value = { for k, s in yandex_vpc_subnet.this : k => s.id } }
output "security_group_ids" {
  value = {
    edge       = yandex_vpc_security_group.edge.id
    app        = yandex_vpc_security_group.app.id
    db         = yandex_vpc_security_group.db.id
    bastion    = yandex_vpc_security_group.bastion.id
    monitoring = yandex_vpc_security_group.monitoring.id
  }
}
