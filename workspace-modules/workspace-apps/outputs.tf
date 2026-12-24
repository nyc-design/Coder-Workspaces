output "agent_metadata_items" {
  value = [
    {
      display_name = "CPU Usage"
      key          = "0_cpu_usage"
      script       = "coder stat cpu"
      interval     = 10
      timeout      = 1
    },
    {
      display_name = "RAM Usage"
      key          = "1_ram_usage"
      script       = "coder stat mem"
      interval     = 10
      timeout      = 1
    },
    # Adds up this workspace's home, workspaces and Docker volumes. The host folders mounted
    # inside them, such as ~/.claude, are left out because every workspace shares them.
    {
      display_name = "Workspace Storage"
      key          = "2_workspace_storage"
      script       = "findmnt -rno TARGET | sed -nE 's#^/(home/coder|workspaces|var/lib/docker)/.#--exclude=&#p' | sudo -n nice -n 19 xargs du -xsc -B1 /home/coder /workspaces /var/lib/docker 2>/dev/null | awk 'END { printf \"%.3g GiB\", $1 / 1024^3 }'"
      interval     = 900
      timeout      = 120
    },
    {
      display_name = "Disk Usage (Host)"
      key          = "3_home_disk"
      script       = "coder stat disk --path $${HOME}"
      interval     = 60
      timeout      = 1
    },
    {
      display_name = "CPU Usage (Host)"
      key          = "4_cpu_usage_host"
      script       = "coder stat cpu --host"
      interval     = 10
      timeout      = 1
    },
    {
      display_name = "Memory Usage (Host)"
      key          = "5_mem_usage_host"
      script       = "coder stat mem --host"
      interval     = 10
      timeout      = 1
    },
  ]
}
