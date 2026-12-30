mock_provider "yandex" {}

variables {
  name          = "t"
  zone          = "kz1-a"
  cidr_prefix   = "10.99"
  service_ports = [8081, 8082]
  admin_cidrs   = ["192.0.2.10/32"]
}

run "only_the_edge_is_public" {
  command = apply # mocked: nothing is created

  assert {
    condition = alltrue([for r in yandex_vpc_security_group.edge.ingress :
    contains([80, 443], r.port != -1 && r.port != null ? r.port : r.from_port) if contains(coalesce(r.v4_cidr_blocks, []), "0.0.0.0/0")])
    error_message = "the edge opens something other than 80 and 443 to the internet"
  }
  assert {
    condition = alltrue([for sg in [yandex_vpc_security_group.app, yandex_vpc_security_group.db, yandex_vpc_security_group.bastion] :
    alltrue([for r in sg.ingress : !contains(coalesce(r.v4_cidr_blocks, []), "0.0.0.0/0")])])
    error_message = "app, database and bastion must not accept traffic from the internet"
  }
  assert {
    condition     = yandex_vpc_subnet.this["data"].route_table_id == null
    error_message = "the database subnet must have no route to the internet"
  }
}

run "ssh_to_the_world_is_refused" {
  command = plan
  variables {
    admin_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.admin_cidrs]
}
