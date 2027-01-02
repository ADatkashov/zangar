# Private, encrypted, versioned buckets. Backups can additionally be write-once (object lock).

variable "name_prefix" { type = string }
variable "buckets" {
  description = "purpose => settings"
  type = map(object({
    noncurrent_days = optional(number, 30)
    expire_days     = optional(number)
    lock_days       = optional(number)
  }))
}

resource "yandex_kms_symmetric_key" "this" {
  name              = "${var.name_prefix}-storage"
  default_algorithm = "AES_256"
  rotation_period   = "8760h"

  lifecycle {
    prevent_destroy = true
  }
}

resource "yandex_storage_bucket" "this" {
  for_each = var.buckets
  bucket   = "${var.name_prefix}-${each.key}"

  anonymous_access_flags {
    read        = false
    list        = false
    config_read = false
  }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = yandex_kms_symmetric_key.this.id
        sse_algorithm     = "aws:kms"
      }
    }
  }

  lifecycle_rule {
    id                                     = "retention"
    enabled                                = true
    abort_incomplete_multipart_upload_days = 7
    noncurrent_version_expiration {
      days = each.value.noncurrent_days
    }
    dynamic "expiration" {
      for_each = each.value.expire_days == null ? [] : [each.value.expire_days]
      content {
        days = expiration.value
      }
    }
  }

  dynamic "object_lock_configuration" {
    for_each = each.value.lock_days == null ? [] : [each.value.lock_days]
    content {
      object_lock_enabled = "Enabled"
      rule {
        default_retention {
          mode = "GOVERNANCE"
          days = object_lock_configuration.value
        }
      }
    }
  }
}

output "kms_key_id" { value = yandex_kms_symmetric_key.this.id }
output "bucket_names" { value = { for k, b in yandex_storage_bucket.this : k => b.bucket } }
