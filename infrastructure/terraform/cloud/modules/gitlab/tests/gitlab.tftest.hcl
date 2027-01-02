mock_provider "yandex" {}

variables {
  owner_approved_spend = true
  folder_id            = "f"
  hostname             = "gitlab.example.test"
  allowed_cidrs        = ["198.51.100.0/24"]
  admin_cidrs          = ["192.0.2.10/32"]
  ssh_public_key       = "ssh-ed25519 AAAA test"
}

run "runners_are_private_and_data_disk_survives" {
  command = plan

  assert {
    condition     = alltrue([for r in yandex_compute_instance.runner : !r.network_interface[0].nat])
    error_message = "runners must not have public addresses"
  }
  assert {
    condition     = yandex_compute_instance.server.secondary_disk != null
    error_message = "GitLab data must live on its own disk"
  }
}

run "no_plan_without_budget_approval" {
  command = plan
  variables {
    owner_approved_spend = false
  }
  expect_failures = [terraform_data.spend_guard]
}
