#!/usr/bin/env python3
"""
generate_inventory.py
Version: 1.0
Description: Parse raw IP mappings from KVM provisioning output and generate a structured Ansible YAML inventory.
Author: Matheus Aguiar <matheus.mc.aguiar@gmail.com>
"""

from pathlib import Path
import sys

automation_dir = Path(__file__).resolve().parent
project_root = automation_dir.parent

ips_file = project_root / "kvm-cloudinit-automation" / "1-provisioning" / "output" / "ips_list"
hosts_file = automation_dir / "inventory" / "hosts.yaml"

if not ips_file.exists():
    print(f">>## [ERROR] Source file {ips_file} was not found.", file=sys.stderr)
    sys.exit(1)

# Parse host:ip pairs from ips_list
hosts = {}
for line in ips_file.read_text().splitlines():
    if ":" in line:
        host, ip = line.split(":", 1)
        hosts[host.strip()] = ip.strip()

# Build and write the Ansible YAML inventory
yaml_lines = [
    "all:",
    "  children:",
    "    manager:",
    "      hosts:",
]
for host, ip in hosts.items():
    yaml_lines.extend([
        f"        {host}:",
        f"          ansible_host: {ip}",
    ])

hosts_file.parent.mkdir(parents=True, exist_ok=True)
hosts_file.write_text("\n".join(yaml_lines) + "\n")
print(f">>## [INFO] Ansible inventory successfully generated at: {hosts_file}")
