output "neon_project_id" { value = module.neon.project_id }
output "isolated_neon_project_ids" { value = { for k, m in module.neon_isolated : k => m.project_id } }
output "databases" { value = { for k, m in module.database : k => m.database_name } }
output "render_urls" { value = { for k, m in module.render : k => m.url } }
