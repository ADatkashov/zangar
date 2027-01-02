# Run once after install: docker compose exec -T gitlab gitlab-rails runner - < harden.rb
settings = ApplicationSetting.current
settings.update!(
  signup_enabled: false,
  require_two_factor_authentication: true,
  two_factor_grace_period: 48,
  default_project_visibility: Gitlab::VisibilityLevel::PRIVATE,
  default_group_visibility: Gitlab::VisibilityLevel::PRIVATE,
  restricted_visibility_levels: [Gitlab::VisibilityLevel::PUBLIC],
  minimum_password_length: 14,
  usage_ping_enabled: false
)
puts "hardened: signup=#{settings.signup_enabled} 2fa=#{settings.require_two_factor_authentication}"
