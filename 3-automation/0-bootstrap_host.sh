#!/bin/bash
# 0-bootstrap_host.sh
# Version: 1.0
# Description: Script to install dependencies before running the playbook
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
# INITIAL VALIDATIONS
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

# Distribution detection
if [ -f /etc/os-release ]; then
    . /etc/os-release
    DISTRO=$ID
else
    echo ">>## [ERROR] Unable to detect distribution (/etc/os-release not present)." >&2
    exit 1
fi

################################################################################
# INTERNAL CONFIGURATION
################################################################################
set -u

################################################################################
# EXECUTION
################################################################################
echo ">>## Initializing dependencies provisioning..."
echo ">>## Detected System: ${NAME} (${DISTRO})"

#-------------------------------------------------------------------------------
# DEBIAN / UBUNTU Installation Flow
#-------------------------------------------------------------------------------
if [[ "$DISTRO" == "debian" || "$DISTRO" == "ubuntu" ]]; then
    echo ">>## Updating APT repositories..."
    apt-get update -y

    echo ">>## Installing Ansible, Python, and authentication utilities..."
    apt-get install -y \
        python3 \
        python3-pip \
        ansible \
        sshpass

#-------------------------------------------------------------------------------
# REDHAT / ROCKY / FEDORA / ALMA Installation Flow
#-------------------------------------------------------------------------------
elif [[ "$DISTRO" == "rhel" || "$DISTRO" == "rocky" || "$DISTRO" == "fedora" || "$DISTRO" == "almalinux" ]]; then
    if [[ "$DISTRO" != "fedora" ]]; then
        echo ">>## Activating EPEL repository (required for Ansible)..."
        dnf install -y epel-release
    fi
    
    echo ">>## Updating DNF cache..."
    dnf makecache

    echo ">>## Installing Ansible, Python, and authentication utilities..."
    dnf install -y \
        python3 \
        python3-pip \
        ansible \
        sshpass

#-------------------------------------------------------------------------------
# Summary
#-------------------------------------------------------------------------------
else
    echo ">>## [ERROR] '${DISTRO}' is not natively supported by this script." >&2
    exit 1
fi

echo ">>## Everything looks good! Host ${DISTRO} is ready to run the playbook!"
