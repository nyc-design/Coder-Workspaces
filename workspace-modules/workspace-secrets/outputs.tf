output "gcp_projects" {
  value = data.google_projects.gcp_projects.projects
}

output "github_pat" {
  value     = data.google_secret_manager_secret_version.github_pat.secret_data
  sensitive = true
}

output "docker_config" {
  value     = data.google_secret_manager_secret_version.docker_config.secret_data
  sensitive = true
}

output "signoz_url" {
  value     = data.google_secret_manager_secret_version.signoz_url.secret_data
  sensitive = true
}

output "signoz_api_key" {
  value     = data.google_secret_manager_secret_version.signoz_api_key.secret_data
  sensitive = true
}

output "codestral_api_key" {
  value     = data.google_secret_manager_secret_version.codestral_api_key.secret_data
  sensitive = true
}

output "asc_key_id" {
  value     = data.google_secret_manager_secret_version.asc_key_id.secret_data
  sensitive = true
}

output "asc_issuer_id" {
  value     = data.google_secret_manager_secret_version.asc_issuer_id.secret_data
  sensitive = true
}

output "asc_private_key" {
  value     = data.google_secret_manager_secret_version.asc_private_key.secret_data
  sensitive = true
}

output "codepen_api_key" {
  value     = data.google_secret_manager_secret_version.codepen_api_key.secret_data
  sensitive = true
}

output "commit_message_api_key" {
  value     = data.google_secret_manager_secret_version.commit_message_api_key.secret_data
  sensitive = true
}
