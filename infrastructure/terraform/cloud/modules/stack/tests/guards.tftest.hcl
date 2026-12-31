# No credentials and no cloud calls: the provider is mocked.
mock_provider "yandex" {}

variables {
  environment          = "prod"
  owner_approved_spend = true
  folder_id            = "f"
  cidr_prefix          = "10.30"
  ssh_public_key       = "ssh-ed25519 AAAA test"
  domain               = "example.test"
  certificate_id       = "cert"
  image_id             = "fd8test"
  size = {
    app_cores = 4, app_memory_gb = 8, app_min = 2, app_max = 6, id_cores = 2, id_memory_gb = 4, id_count = 2,
    db_preset = "s3-c2-m8", db_disk_gb = 100, db_disk_max_gb = 500, db_hosts = 2, backup_days = 35
  }
}

run "approved_prod_plans" {
  command = plan
}

run "no_plan_without_budget_approval" {
  command = plan
  variables {
    owner_approved_spend = false
  }
  expect_failures = [terraform_data.spend_guard]
}

run "prod_refuses_a_single_database_host" {
  command = plan
  variables {
    size = {
      app_cores = 4, app_memory_gb = 8, app_min = 2, app_max = 6, id_cores = 2, id_memory_gb = 4, id_count = 2,
      db_preset = "s3-c2-m8", db_disk_gb = 100, db_disk_max_gb = 500, db_hosts = 1, backup_days = 35
    }
  }
  expect_failures = [terraform_data.spend_guard]
}

run "stage_refuses_plain_http" {
  command = plan
  variables {
    environment    = "stage"
    certificate_id = ""
  }
  expect_failures = [terraform_data.spend_guard]
}

run "data_stays_in_kazakhstan" {
  command = plan
  variables {
    zone = "ru-central1-a"
  }
  expect_failures = [var.zone]
}

run "prod_pins_the_os_image" {
  command = plan
  variables {
    image_id = ""
  }
  expect_failures = [terraform_data.spend_guard]
}

run "monitoring_host_is_optional" {
  command = plan
  variables {
    monitoring = true
  }
  assert {
    condition     = length(module.monitoring) == 1
    error_message = "the monitoring host is created when asked for"
  }
}
