locals {
  # Prints the disk space used by the folders put in place of %s, such as "1.2G".
  # The host folders mounted inside the home volume, such as ~/.claude, are left out
  # by name, because they are on the same disk and every workspace shares them.
  volume_size_script = "findmnt -rno TARGET | sed -nE 's#^/(home/coder|workspaces|var/lib/docker)/.#--exclude=&#p' | sudo -n nice -n 19 xargs du -xsch %s 2>/dev/null | tail -n 1 | cut -f1"

  volume_metadata_items = [
    for index, volume in [
      { name = "Workspace Storage (Total)", paths = "/home/coder /workspaces /var/lib/docker" },
      { name = "Home Volume", paths = "/home/coder" },
      { name = "Workspaces Volume", paths = "/workspaces" },
      { name = "Docker Volume", paths = "/var/lib/docker" },
      ] : {
      display_name = volume.name
      key          = "8_${index}_volume_size"
      script       = format(local.volume_size_script, volume.paths)
      interval     = 900
      timeout      = 120
    }
  ]
}

output "agent_metadata_items" {
  value = concat([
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
    {
      display_name = "Load Average (Host)"
      key          = "6_load_host"
      script       = "echo \"`cat /proc/loadavg | awk '{ print $1 }'` `nproc`\" | awk '{ printf \"%0.2f\", $1/$2 }'"
      interval     = 60
      timeout      = 1
    },
    {
      display_name = "Swap Usage (Host)"
      key          = "7_swap_host"
      script       = "free -b | awk '/^Swap/ { printf(\"%.1f/%.1f\", $3/1024.0/1024.0/1024.0, $2/1024.0/1024.0/1024.0) }'"
      interval     = 10
      timeout      = 1
    },
  ], local.volume_metadata_items)
}
