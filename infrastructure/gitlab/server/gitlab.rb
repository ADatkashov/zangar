# Omnibus settings. No secret belongs here; GitLab generates its own into /etc/gitlab/gitlab-secrets.json.
external_url ENV.fetch('GITLAB_EXTERNAL_URL')

if (registry = ENV['GITLAB_REGISTRY_URL']) && !registry.empty?
  registry_external_url registry
end

# Sized for a small team on 8 vCPU / 16 GB (docs/infrastructure/GITLAB.md).
puma['worker_processes'] = 4
sidekiq['concurrency'] = 20

# Metrics are scraped by the shared platform (ZANGAR-SRE), not by a second Prometheus inside GitLab.
prometheus_monitoring['enable'] = false

gitlab_rails['backup_keep_time'] = 172_800
gitlab_rails['gitlab_shell_ssh_port'] = 22
