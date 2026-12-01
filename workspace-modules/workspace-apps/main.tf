terraform {
  required_providers {
    coder = {
      source = "coder/coder"
    }
  }
}

data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

# Per-editor resources (code-server, vscode-web) and their locals live in
# their own .tf files alongside this one — Terraform merges all .tf files
# in this directory into the same module. The remaining apps below are
# short enough (one module call or one coder_app block each) that keeping
# them together here stays readable.
#
# Icons: Coder's bundled /icon/<name>.svg when it is the app's own logo, else
# the upstream logo via jsDelivr pinned to a commit so it can't move.
# code-server's own mark is monochrome and transparent, so icons/code-server.svg
# puts it on a tile (visible on dark themes, distinct from VS Code's logo).

module "vscode-desktop" {
  count   = var.enable_apps && var.enable_vscode_desktop ? 1 : 0
  source  = "registry.coder.com/coder/vscode-desktop-core/coder"
  version = "1.0.2"

  agent_id = var.agent_id

  coder_app_icon         = "/icon/code.svg"
  coder_app_slug         = "vscode"
  coder_app_display_name = "VS Code Desktop"
  coder_app_order        = 5

  folder   = "/workspaces/${var.project_name}"
  protocol = "vscode"
}

module "cursor" {
  count    = var.enable_apps && var.enable_cursor ? 1 : 0
  source   = "registry.coder.com/coder/cursor/coder"
  version  = "1.2.1"
  agent_id = var.agent_id
  folder   = "/workspaces/${var.project_name}"
  order    = 6
}

resource "coder_app" "neovim" {
  count        = var.enable_apps && var.enable_neovim ? 1 : 0
  agent_id     = var.agent_id
  slug         = "neovim"
  display_name = "Neovim"
  icon         = "https://cdn.jsdelivr.net/gh/neovim/neovim.github.io@37046d568c722d4115d6ba5fed081c83bbd096ac/static/logos/neovim-mark.svg"
  command      = "nvim"
  order        = 7
}

module "filebrowser" {
  count         = var.enable_apps && var.enable_filebrowser ? 1 : 0
  source        = "registry.coder.com/coder/filebrowser/coder"
  version       = "1.0.23"
  agent_id      = var.agent_id
  folder        = "/workspaces/${var.project_name}"
  database_path = "/tmp/filebrowser.db"
  order         = 4
}

# Unified Codex / Claude / Alibaba usage dashboard served by
# host-services/codexbar (replaces the per-provider vendor links).
resource "coder_app" "ai_usage" {
  count        = var.enable_apps && var.ai_usage_url != "" ? 1 : 0
  agent_id     = var.agent_id
  slug         = "ai-usage"
  display_name = "AI Usage"
  icon         = "https://cdn.jsdelivr.net/gh/steipete/CodexBar@a26ca57b518667a659d69524c473af2735069612/docs/icon.png"
  url          = var.ai_usage_url
  external     = true
  open_in      = "tab"
  order        = 1
}

# The workspace's repository on github.com. Only rendered when the template
# supplies a URL, which it does for existing-repo workspaces; new projects are
# scaffolded from Project-Scaffolds and have no repo of their own to link to.
resource "coder_app" "github_repo" {
  count        = var.enable_apps && var.enable_repo_link && var.repo_html_url != "" ? 1 : 0
  agent_id     = var.agent_id
  slug         = "github-repo"
  display_name = "GitHub Repository"
  icon         = "/icon/github.svg"
  url          = var.repo_html_url
  external     = true
  open_in      = "tab"
  order        = 3
}
