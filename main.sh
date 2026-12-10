#!/bin/bash
# main.sh
# Version: 1.0
# Description: Main Script for ansible-docker-swarm-cluster
# Author: Matheus Aguiar <matheus.mc.aguiar@gmail.com>
#
#-------------------------------------------------------------------------------
# Prerequisites:
# 	- Root privileges (sudo)
#
################################################################################
# INTERNAL CONFIGURATION
################################################################################
set -eo pipefail

################################################################################
# INITIAL VALIDATION
################################################################################
# Ensure no arguments are passed
if [ $# -ge 1 ]; then
	echo ">>## [ERROR] This script does not accept arguments." >&2
	exit 1
fi

# Must be run via sudo
if [ "$EUID" -ne 0 ] || [ -z "$SUDO_USER" ]; then
	echo ">>## [ERROR] This script must be run with sudo." >&2
	exit 1
fi

################################################################################
# EXECUTION
################################################################################
REAL_USER="$SUDO_USER"
SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
KVM_SUBMODULE_DIR="$SCRIPT_DIR/kvm-cloudinit-automation"
KNOWN_HOSTS_FILE="$SCRIPT_DIR/3-automation/known_hosts"

echo "============================================================="
echo ">>## [STEP 1] Starting Infrastructure Provisioning (KVM)..."
echo "============================================================="
if [ ! -f "$KVM_SUBMODULE_DIR/main.sh" ]; then
    echo ">>## [ERROR] KVM submodule not found at $KVM_SUBMODULE_DIR" >&2
    echo ">>## Make sure to initialize it with: git submodule update --init" >&2
    exit 1
fi
# Run the infrastructure provisioning orchestrator
"$KVM_SUBMODULE_DIR/main.sh"

echo "============================================================="
echo ">>## [STEP 2] Installing Ansible Dependencies on Host..."
echo "============================================================="
"$SCRIPT_DIR/3-automation/0-bootstrap_host.sh"

echo "============================================================="
echo ">>## [STEP 3] Generating Structured Ansible Inventory..."
echo "============================================================="
# Run Python as the real user to generate files with proper ownership
sudo -u "$REAL_USER" python3 "$SCRIPT_DIR/3-automation/generate_inventory.py"

echo "============================================================="
echo ">>## [STEP 4] Adding SSH Host Keys to known_hosts..."
echo "============================================================="
rm -f "$KNOWN_HOSTS_FILE"
for IP in $(cut -d: -f2 "$KVM_SUBMODULE_DIR/1-provisioning/output/ips_list"); do
	sudo -u "$REAL_USER" ssh-keyscan -H "$IP" >> "$KNOWN_HOSTS_FILE"
done
chown "$REAL_USER:$REAL_USER" "$KNOWN_HOSTS_FILE"
chmod 644 "$KNOWN_HOSTS_FILE"

echo "============================================================="
echo ">>## [STEP 5] Running Ansible Playbook..."
echo "============================================================="
cd "$SCRIPT_DIR/3-automation"
sudo -u "$REAL_USER" ansible-playbook site.yml
