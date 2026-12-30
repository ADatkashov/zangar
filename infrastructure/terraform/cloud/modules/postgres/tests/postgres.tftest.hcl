mock_provider "yandex" {}

variables {
  name                = "t"
  environment         = "PRODUCTION"
  zone                = "kz1-a"
  network_id          = "n"
  subnet_id           = "s"
  security_group_id   = "g"
  preset              = "s3-c2-m8"
  disk_gb             = 20
  disk_limit_gb       = 50
  host_count          = 2
  backup_retain_days  = 14
  deletion_protection = true
  databases = {
    a = { owner = "a_migrator", apps = ["a_app"] }
    p = { owner = "p_migrator", apps = ["f_app", "c_app"] }
  }
}

run "private_protected_and_isolated" {
  command = plan

  assert {
    condition     = length(yandex_mdb_postgresql_cluster.this.host) == 2 && alltrue([for h in yandex_mdb_postgresql_cluster.this.host : h.assign_public_ip == false])
    error_message = "database hosts must be private"
  }
  assert {
    condition     = yandex_mdb_postgresql_cluster.this.deletion_protection
    error_message = "deletion protection is off"
  }
  assert {
    condition     = alltrue([for u in yandex_mdb_postgresql_user.owner : u.generate_password && u.password == null])
    error_message = "owner passwords are generated, never in state"
  }
  assert {
    condition     = length(yandex_mdb_postgresql_user.app) == 3 && alltrue([for u in yandex_mdb_postgresql_user.app : u.generate_password && u.password == null && length(u.permission) == 1])
    error_message = "every runtime role has a generated password and reaches exactly one database"
  }
}
