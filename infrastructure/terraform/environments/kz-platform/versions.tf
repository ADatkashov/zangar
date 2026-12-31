terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    yandex = { source = "yandex-cloud/yandex", version = "0.272.0" }
  }
  cloud {
    workspaces {
      name = "zangar-kz-platform"
    }
  }
}
