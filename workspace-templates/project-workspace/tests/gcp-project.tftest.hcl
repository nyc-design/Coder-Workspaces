mock_provider "coder" {}
mock_provider "docker" {}
mock_provider "google" {}
mock_provider "http" {}

override_module { target = module.workspace_devcontainer }
override_module { target = module.workspace_secrets }
override_module { target = module.workspace_runtime }
override_module { target = module.workspace_startup }

override_data {
  target = data.coder_provisioner.me
  values = { arch = "arm64" }
}
override_data {
  target = data.coder_workspace.me
  values = { start_count = 1 }
}
override_data {
  target = data.coder_parameter.is_existing_project
  values = { value = "existing" }
}
override_data {
  target = data.coder_parameter.repo_name
  values = { value = "demo" }
}
override_data {
  target = data.coder_parameter.gcp_project_name
  values = { value = "" }
}
override_data {
  target = data.http.repo_gcp_project
  values = { status_code = 200, response_body = "{\"value\":\"demo-project\"}" }
}

run "repo_variable" {
  command = plan
  plan_options { target = [module.workspace_runtime] }
  assert {
    condition     = local.gcp_project == "demo-project"
    error_message = "Use the repository variable when no override is supplied."
  }
}

run "explicit_override" {
  command = plan
  plan_options { target = [module.workspace_runtime] }
  override_data {
    target = data.coder_parameter.gcp_project_name
    values = { value = "other-project" }
  }
  assert {
    condition     = local.gcp_project == "other-project" && length(data.http.repo_gcp_project) == 0
    error_message = "An explicit project must bypass GitHub."
  }
}

run "missing_variable" {
  command = plan
  plan_options { target = [module.workspace_runtime] }
  override_data {
    target = data.http.repo_gcp_project
    values = { status_code = 404, response_body = "{}" }
  }
  assert {
    condition     = local.gcp_project == ""
    error_message = "A missing variable must not enable startup secrets."
  }
}

run "permission_denied" {
  command = plan
  plan_options { target = [module.workspace_runtime] }
  override_data {
    target = data.http.repo_gcp_project
    values = { status_code = 403, response_body = "{}" }
  }
  expect_failures = [data.http.repo_gcp_project[0]]
}

run "invalid_project_id" {
  command = plan
  plan_options { target = [module.workspace_runtime] }
  override_data {
    target = data.http.repo_gcp_project
    values = { status_code = 200, response_body = "{\"value\":\"not a project ID\"}" }
  }
  expect_failures = [data.http.repo_gcp_project[0]]
}

run "new_project" {
  command = plan
  plan_options { target = [module.workspace_runtime] }
  override_data {
    target = data.coder_parameter.is_existing_project
    values = { value = "new" }
  }
  assert {
    condition     = local.gcp_project == "" && length(data.http.repo_gcp_project) == 0
    error_message = "Never load secrets from the scaffold repository."
  }
}
