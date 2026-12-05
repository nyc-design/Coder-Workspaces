terraform {
  required_providers {
    coder = {
      source  = "coder/coder"
      version = ">= 2.13.0"
    }
    docker = {
      source = "kreuzwerker/docker"
    }
    http = {
      source = "hashicorp/http"
    }
    google = {
      source = "hashicorp/google"
      version = "7.0.1"
    }
  }
}
#rebuild

provider "coder" {}

data "coder_provisioner" "me" {}
data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

provider "docker" {}

provider "google" {
  project = "coder-nt"
  region  = "us-central1"
  zone    = "us-central1-c"
}

data "coder_external_auth" "github" {
   id = "github-auth"
}

module "workspace_secrets" {
  source = "git::https://github.com/nyc-design/Coder-Workspaces.git//workspace-modules/workspace-secrets?ref=main"
}

module "workspace_startup" {
  source = "git::https://github.com/nyc-design/Coder-Workspaces.git//workspace-modules/workspace-startup?ref=main"
}

locals {
  github_username = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
}

data "coder_parameter" "workspace_mode" {
  name         = "workspace_mode"
  display_name = "Workspace Mode"
  type         = "string"
  default      = "self"
  description  = "self = personal IDE workspace. agent = AI-agent-managed workspace. Coder Agents creating a workspace on behalf of a user should set this to 'agent'."
  order        = -1

  option {
    name  = "Personal IDE"
    value = "self"
  }
  option {
    name  = "AI Agent"
    value = "agent"
  }
}

data "coder_parameter" "is_existing_project" {
  name         = "is_existing_project"
  display_name = "Project Type"
  type         = "string"
  default      = "existing"
  description  = "existing = clone a GitHub repository owned by the workspace user. new = scaffold a fresh project from nyc-design/Project-Scaffolds."
  order        = 0

  option {
    name  = "Existing Repository"
    value = "existing"
  }
  option {
    name  = "New Project"
    value = "new"
  }
}

data "coder_parameter" "repo_name" {
  count        = data.coder_parameter.is_existing_project.value == "existing" ? 1 : 0
  name         = "repo_name"
  display_name = "GitHub Repository"
  description  = "Just the repo name, no owner (e.g. 'shadowscout', not 'nyc-design/shadowscout'). Resolves to https://github.com/<workspace-owner>/<repo_name>.git."
  type         = "string"
  form_type    = "input"
  order        = 1
}

data "coder_parameter" "gcp_project_name" {
  count        = data.coder_parameter.is_existing_project.value == "existing" ? 1 : 0
  name         = "gcp_project_name"
  display_name = "GCP Project (Optional)"
  default      = ""
  description  = "Override the repository's GCP_PROJECT_ID Actions variable. When either is set, startup loads that project's secrets. Leave both unset to skip loading project secrets."
  type         = "string"
  form_type    = "input"
  order        = 2
}

data "coder_parameter" "new_project_type" {
  count        = data.coder_parameter.is_existing_project.value == "new" ? 1 : 0
  name         = "new_project_type"
  display_name = "New Project Type"
  type         = "string"
  default      = "base"
  description  = "Project scaffold: base = minimal git repo, python = uv+ruff+pytest, vite = React+TypeScript+Tailwind+Biome+Vitest+Playwright, rust = cargo+clippy+rustfmt, cpp = CMake+vcpkg+GoogleTest, fullstack = FastAPI backend + Vite/React frontend monorepo."
  order        = 1

  option {
    name  = "Base"
    value = "base"
  }
  option {
    name  = "Python (uv, ruff, pytest, FastAPI-ready)"
    value = "python"
  }
  option {
    name  = "Vite (React, TypeScript, Tailwind, Biome, Vitest, Playwright)"
    value = "vite"
  }
  option {
    name  = "Rust (cargo, clippy, rustfmt, rust-analyzer)"
    value = "rust"
  }
  option {
    name  = "C++ (CMake, vcpkg, GoogleTest)"
    value = "cpp"
  }
  option {
    name  = "Fullstack (FastAPI + Vite/React)"
    value = "fullstack"
  }
}

data "coder_parameter" "new_project_name" {
  count        = data.coder_parameter.is_existing_project.value == "new" ? 1 : 0
  name         = "project_name"
  display_name = "Project Name"
  type         = "string"
  default      = "my-new-project"
  description  = "Used as the workspace dir under /workspaces/, the GitHub repo name if create_github_repo is true, and the Coder workspace name. kebab-case recommended."
  order        = 2
}

# Step 1: Existing vs New Project
locals {
  # Determine if this is a new project
  is_new_project = data.coder_parameter.is_existing_project.value == "new"

  # Project name logic
  project_name = local.is_new_project ? data.coder_parameter.new_project_name[0].value : data.coder_parameter.repo_name[0].value

  # Project type for workspace image selection
  project_type = local.is_new_project ? data.coder_parameter.new_project_type[0].value : "base"

  gcp_project_override = local.is_new_project ? "" : trimspace(data.coder_parameter.gcp_project_name[0].value)
  gcp_project          = local.gcp_project_override != "" ? local.gcp_project_override : local.repo_gcp_project
  github_token         = data.coder_external_auth.github.access_token != "" ? data.coder_external_auth.github.access_token : module.workspace_secrets.github_pat

  # Container configuration
  git_author_name  = coalesce(data.coder_workspace_owner.me.full_name, data.coder_workspace_owner.me.name)
  git_author_email = data.coder_workspace_owner.me.email
}


locals {
  new_repo_url = local.is_new_project ? "https://github.com/nyc-design/Project-Scaffolds.git#scaffold/${local.project_type}" : ""

  existing_repo_url = local.is_new_project ? "" : "https://github.com/${local.github_username}/${data.coder_parameter.repo_name[0].value}.git"

  repo_url = local.is_new_project ? local.new_repo_url : local.existing_repo_url

  # Browser URL for the GitHub Repository app. Empty for new projects: those
  # clone Project-Scaffolds, so there is no repo of the workspace's own yet.
  repo_html_url = local.is_new_project ? "" : trimsuffix(local.existing_repo_url, ".git")

  # What gets cloned into /workspaces/<project> and searched for
  # .devcontainer/devcontainer.json: the repository itself, or the scaffold
  # branch a new project starts from. Empty while the template is imported,
  # when Coder plans with empty parameters.
  devcontainer_repo = local.is_new_project ? "nyc-design/Project-Scaffolds" : (local.project_name != "" ? "${local.github_username}/${local.project_name}" : "")
  devcontainer_ref  = local.is_new_project ? "scaffold/${local.project_type}" : ""
}

# Only a named existing repository can opt into loading secrets at startup.
data "http" "repo_gcp_project" {
  count = !local.is_new_project && local.project_name != "" && local.gcp_project_override == "" ? data.coder_workspace.me.start_count : 0
  url   = "https://api.github.com/repos/${urlencode(local.github_username)}/${urlencode(local.project_name)}/actions/variables/GCP_PROJECT_ID"
  request_headers = {
    Accept        = "application/vnd.github+json"
    Authorization = "Bearer ${local.github_token}"
  }

  lifecycle {
    postcondition {
      condition     = contains([200, 404], self.status_code)
      error_message = "Cannot read the GCP_PROJECT_ID repository variable (GitHub HTTP ${self.status_code}). Check the workspace GitHub token's Variables: read access, or supply gcp_project_name."
    }
    postcondition {
      condition     = self.status_code != 200 || can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", jsondecode(self.response_body).value))
      error_message = "The repository's GCP_PROJECT_ID variable must contain a valid GCP project ID."
    }
  }
}

locals {
  repo_gcp_project = one(data.http.repo_gcp_project[*].status_code) == 200 ? jsondecode(data.http.repo_gcp_project[0].response_body).value : ""
}

# Resolves the project's devcontainer image and runs it directly. The container
# entrypoint clones the repository before the agent starts; the agent's
# startup script then runs the devcontainer lifecycle commands and the
# workspace init pipeline.
module "workspace_devcontainer" {
  source           = "git::https://github.com/nyc-design/Coder-Workspaces.git//workspace-modules/workspace-devcontainer?ref=main"
  start_count      = data.coder_workspace.me.start_count
  agent_token      = coder_agent.main.token
  access_url       = data.coder_workspace.me.access_url
  init_script      = coder_agent.main.init_script
  agent_env        = coder_agent.main.env
  repo             = local.devcontainer_repo
  repo_ref         = local.devcontainer_ref
  github_token     = local.github_token
  workspace_folder = "/workspaces/${local.project_name}"
  fallback_image   = "ghcr.io/nyc-design/workspace-images/base-dev:latest"
  startup_script   = module.workspace_startup.startup_script
}

module "workspace_apps_metadata" {
  source      = "git::https://github.com/nyc-design/Coder-Workspaces.git//workspace-modules/workspace-apps?ref=main"
  enable_apps = false
}

resource "coder_agent" "main" {
  arch           = data.coder_provisioner.me.arch
  os             = "linux"
  startup_script = module.workspace_devcontainer.startup_script

  dir = "/workspaces/${local.project_name}"

  env = {
    GIT_AUTHOR_NAME     = local.git_author_name
    GIT_AUTHOR_EMAIL    = local.git_author_email
    GIT_COMMITTER_NAME  = local.git_author_name
    GIT_COMMITTER_EMAIL = local.git_author_email

    # Coder Agents (chatd) defaults SkillsDirs to `.agents/skills`
    CODER_AGENT_EXP_SKILLS_DIRS = "~/.agents/skills,.agents/skills"
    # Image-provided workspace MCP servers (vite-dev: Playwright) plus the
    # project's own .mcp.json (chatd's default). Missing files are skipped.
    CODER_AGENT_EXP_MCP_CONFIG_FILES = "/usr/local/share/workspace-mcp/mcp.json,.mcp.json"
  }

  display_apps {
    vscode          = false
    vscode_insiders = false
    web_terminal    = true
  }

  dynamic "metadata" {
    for_each = module.workspace_apps_metadata.agent_metadata_items
    content {
      display_name = metadata.value.display_name
      key          = metadata.value.key
      script       = metadata.value.script
      interval     = metadata.value.interval
      timeout      = metadata.value.timeout
    }
  }
}

module "workspace_runtime" {
  source                     = "git::https://github.com/nyc-design/Coder-Workspaces.git//workspace-modules/workspace-runtime?ref=main"
  start_count                = data.coder_workspace.me.start_count
  devcontainer_builder_image = module.workspace_devcontainer.image_id
  entrypoint                 = module.workspace_devcontainer.entrypoint
  owner_name                 = data.coder_workspace_owner.me.name
  owner_id                   = data.coder_workspace_owner.me.id
  workspace_id               = data.coder_workspace.me.id
  workspace_name             = data.coder_workspace.me.name
  agent_id                   = coder_agent.main.id
  docker_env                 = module.workspace_devcontainer.docker_env
  github_pat                 = module.workspace_secrets.github_pat

  extra_env = concat(
    [
      "SIGNOZ_URL=${module.workspace_secrets.signoz_url}",
      "SIGNOZ_API_KEY=${module.workspace_secrets.signoz_api_key}",
      "CODESTRAL_API_KEY=${module.workspace_secrets.codestral_api_key}",
      "ASC_KEY_ID=${module.workspace_secrets.asc_key_id}",
      "ASC_ISSUER_ID=${module.workspace_secrets.asc_issuer_id}",
      "ASC_PRIVATE_KEY=${module.workspace_secrets.asc_private_key}",
      "CODEPEN_API_KEY=${module.workspace_secrets.codepen_api_key}",
    ],
    local.is_new_project ? [
      "CODER_NEW_PROJECT=true",
      "NEW_PROJECT_TYPE=${local.project_type}",
      "CODER_PROJECT_NAME=${local.project_name}",
      "CODER_GITHUB_REPO_URL=${local.repo_url}",
    ] : [],
    local.gcp_project != "" ? [
      "CODER_GCP_PROJECT=${local.gcp_project}",
      "GOOGLE_CLOUD_PROJECT=${local.gcp_project}",
    ] : [
      "GOOGLE_CLOUD_PROJECT=coder-nt",
    ]
  )

  extra_mounts = [
    { container_path = "/home/coder/.claude.json", host_path = "/home/ubuntu/secrets/.claude.json", read_only = false }
  ]
}

module "workspace_apps" {
  count              = data.coder_workspace.me.start_count
  source             = "git::https://github.com/nyc-design/Coder-Workspaces.git//workspace-modules/workspace-apps?ref=main"
  agent_id           = coder_agent.main.id
  project_name       = local.project_name
  repo_html_url      = local.repo_html_url
  enable_apps        = true
  enable_vscode_web  = false
  enable_neovim      = false
}

