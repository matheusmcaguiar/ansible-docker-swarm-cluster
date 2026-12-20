# Automated Docker Swarm Cluster Orchestration with Ansible

[Português](#portugues) | [English](#english)

---

<a name="portugues"></a>
## 🇧🇷 [BR] Orquestração Automatizada de Cluster Docker Swarm com Ansible

Este projeto implementa uma pipeline completa de *Infrastructure as Code (IaC)* e *Configuration Management* para o provisionamento e configuração automatizada de um cluster **Docker Swarm** em alta disponibilidade (Multi-Manager). Ele integra o projeto [kvm-cloudinit-automation](https://github.com/matheusmcaguiar/kvm-cloudinit-automation) via **Git Submodules** para criar as máquinas virtuais sob demanda e utiliza **Python** e **Ansible** (estruturado em *Roles* modulares) para configurar o sistema operacional, instalar o Docker Engine e inicializar o cluster.

### 🏗️ Arquitetura e Recursos Técnicos
* **Arquitetura Modular via Git Submodules:** Desacopla a camada de provisionamento de infraestrutura (`kvm-cloudinit-automation`) da camada de gerenciamento de configuração (`3-automation`), promovendo reutilização de código e manutenibilidade.
* **Geração Dinâmica de Inventário em Python:** O script `generate_inventory.py` lê a lista bruta de IPs gerada pelo provisionador (`1-provisioning/output/ips_list`) e constrói dinamicamente um inventário YAML estruturado (`3-automation/inventory/hosts.yaml`) pronto para o Ansible.
* **Segurança SSH Isolada (`known_hosts` local):** O orquestrador `main.sh` captura as chaves públicas dos novos nós via `ssh-keyscan` e as armazena em um arquivo `known_hosts` isolado dentro do diretório do projeto, evitando poluir o `~/.ssh/known_hosts` do usuário ou desabilitar a verificação de integridade (`StrictHostKeyChecking`).
* **Roles Idempotentes do Ansible:**
  * `os_setup`: Prepara o sistema operacional base com utilitários essenciais (`tar`, `iproute`).
  * `security_hardening`: Aplica práticas de DevSecOps no sistema operacional antes da exposição de serviços — valida a existência de chaves SSH antes de bloquear senhas e login `root` (`00-hardening.conf`), configura proteção contra força bruta com `fail2ban` (backend `systemd`) e habilita atualizações automáticas de segurança via `dnf-automatic`.
  * `docker_install`: Remove pacotes conflitantes (Podman/Buildah), configura o repositório oficial do Docker CE e instala o Docker Engine.
  * `swarm_cluster`: Configura as regras de firewall (`firewalld`) para as portas de gerenciamento, descoberta e rede overlay (`2377/tcp`, `7946/tcp`, `7946/udp`, `4789/udp`), inicializa o cluster no nó manager primário e ingressa automaticamente os demais nós usando tokens recuperados em tempo de execução.
  * `registry_deploy`: Configura o daemon do Docker para suportar registries privados na sub-rede local (`daemon.json`), libera a porta no firewall e implanta um Docker Registry persistente no cluster Swarm.
  * `app_deploy`: Compila uma aplicação Go via *multi-stage build*, envia a imagem para o registry privado local, implanta uma stack multi-container em rede *overlay* (`webapp`, `nginx` como proxy reverso e `redis`) com *rolling updates* e remove imagens pendentes (*dangling*). 
  * `monitoring_deploy`: Libera as portas das interfaces web no firewall (`3000/tcp` e `9090/tcp`), implanta uma stack de observabilidade no Swarm com **Prometheus**, **Grafana** (provisionado automaticamente com datasource) e **Node Exporter** em modo `global` com descoberta dinâmica via DNS (`dns_sd_configs`) e versionamento de configurações por hash (`configs`).

### 🛠️ Pré-requisitos do Ambiente
* **Sistema Operacional:** Linux com suporte a virtualização KVM (testado em Debian / Ubuntu / RHEL / Rocky Linux / AlmaLinux / Fedora).
* **Privilégios:** Acesso administrativo (`sudo`).
* **Chave SSH:** Existência de uma chave pública em `~/.ssh/` (utilizada pelo submódulo KVM para acesso sem senha aos nós).
* **Pacotes instalados automaticamente pelos scripts de bootstrap:** `python3`, `python3-pip`, `ansible`, `sshpass` (além das dependências KVM/Libvirt gerenciadas pelo submódulo).

### 📂 Estrutura do Projeto
```text
📁 ansible-docker-swarm-cluster/
├── ⚡ main.sh
├── 📄 README.md
├── 🔗 kvm-cloudinit-automation/          # Git Submodule (Camada de Provisionamento)
└── 📁 3-automation/
    ├── ⚡ 0-bootstrap_host.sh
    ├── ⚙️ ansible.cfg
    ├── 🐍 generate_inventory.py
    ├── 📜 site.yml
    ├── 📝 ansible-execution.log          # (gerado após a execução)
    ├── 🔐 known_hosts                    # (gerado após a execução)
    ├── 📁 group_vars/
    │   └── ⚙️ all.yml
    ├── 📁 inventory/
    │   └── 📋 hosts.yaml                 # (gerado após a execução)
    └── 📁 roles/
        ├── 📁 os_setup/
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 security_hardening/
        │   ├── 📁 defaults/
        │   │   └── 📄 main.yml
        │   ├── 📁 handlers/
        │   │   └── 📄 main.yml
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 docker_install/
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 swarm_cluster/
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 registry_deploy/
        │   ├── 📁 handlers/
        │   │   └── 📄 main.yml
        │   ├── 📁 tasks/
        │   │   └── 📄 main.yml
        │   └── 📁 templates/
        │       ├── 🧩 daemon.json.j2
        │       └── 🧩 docker-compose-registry.yml.j2
        ├── 📁 app_deploy/
        │   ├── 📁 tasks/
        │   │   └── 📄 main.yml
        │   └── 📁 templates/
        │       └── 🧩 docker-compose-app.yml.j2
        └── 📁 monitoring_deploy/
            ├── 📁 tasks/
            │   └── 📄 main.yml
            └── 📁 templates/
                ├── 🧩 docker-compose-monitoring.yml.j2
                └── 🧩 prometheus.yml.j2


```

### 🚀 Como Utilizar
1. Clone o repositório incluindo o submódulo de infraestrutura:
   ```bash
   git clone --recurse-submodules https://github.com/matheusmcaguiar/ansible-docker-swarm-cluster.git
   ```
   > ℹ️ **Nota:** Caso já tenha clonado o repositório sem a flag `--recurse-submodules`, inicialize o submódulo manualmente com:
   > ```bash
   > git submodule update --init --recursive
   > ```

2. Execute o orquestrador principal a partir da raiz do projeto:
   ```bash
   cd ansible-docker-swarm-cluster
   sudo ./main.sh
   ```
   O script executará sequencialmente:
   1. O provisionamento das VMs via `kvm-cloudinit-automation/main.sh` (solicitará a definição de senha para o usuário das VMs na primeira execução).
   2. A instalação das dependências do Ansible no host controlador (`0-bootstrap_host.sh`).
   3. A geração do inventário dinâmico (`generate_inventory.py`).
   4. O registro das chaves SSH dos nós no `known_hosts` isolado.
   5. A execução do playbook `site.yml` para configurar o cluster Docker Swarm.

3. Valide o cluster acessando qualquer um dos nós managers via SSH:
   ```bash
   ssh sysadmin@<IP_DO_NO_MANAGER>
   docker node ls
   ```
   Saída esperada (exemplo com 3 nós managers):
   ```text
   ID                            HOSTNAME   STATUS    AVAILABILITY   MANAGER STATUS   ENGINE VERSION
   j1ypv89uwqq23o8o09nyw6wbe *   lab-1      Ready     Active         Reachable        29.10.1
   etlepgdayfme9pcm5922an1s9     lab-2      Ready     Active         Reachable        29.10.1
   prwenanfr8u0sj07zx60m1y0j     lab-3      Ready     Active         Leader           29.10.1
   ```
4. Acesse os serviços implantados no cluster através do navegador ou `curl` usando o IP de qualquer nó (via *Swarm Routing Mesh*):
   * **Proxy Reverso (Nginx) encaminhando para Aplicação Web (Go):** `http://<IP_DO_NO>:80`
   * **Prometheus:** `http://<IP_DO_NO>:9090`
5. Acesse o serviço Grafana usando o IP do primeiro nó:
   * **Grafana:** `http://<IP_DO_NO-1>:3000` (usuário e senha padrão: `admin` / `admin`)

### 🧹 Limpeza do Ambiente
Para destruir as máquinas virtuais criadas e resetar o ambiente de laboratório, utilize os comandos de gestão de ciclo de vida do submódulo:
```bash
# Remove apenas as VMs do laboratório (mantém a imagem base)
sudo kvm-cloudinit-automation/1-provisioning/vm_create.sh demolish

# Remove as VMs, a imagem base (Backing File) e a rede virtual
sudo kvm-cloudinit-automation/1-provisioning/vm_create.sh annihilate
```

### 🗺️ Roadmap de Evolução do Projeto
* [x] **Etapa 1:** Provisionamento automatizado via submódulo KVM, inventário dinâmico e inicialização do cluster Docker Swarm HA.
* [x] **Etapa 2:** Hardening de segurança do sistema operacional e SSH (`security_hardening`).
* [x] **Etapa 3:** Deploy de Registry privado local e aplicação distribuída (`registry_deploy` & `app_deploy`).
* [x] **Etapa 4:** Stack de observabilidade e monitoramento de métricas com Prometheus e Grafana (`monitoring_deploy`).

---
<a name="english"></a>
## 🇺🇸 [EN] Automated Docker Swarm Cluster Orchestration with Ansible

This project implements a complete *Infrastructure as Code (IaC)* and *Configuration Management* pipeline for the automated provisioning and configuration of a High-Availability (Multi-Manager) **Docker Swarm** cluster. It integrates the [kvm-cloudinit-automation](https://github.com/matheusmcaguiar/kvm-cloudinit-automation) project via **Git Submodules** to spin up virtual machines on demand and uses **Python** and **Ansible** (structured into modular *Roles*) to configure the operating system, install Docker Engine, and initialize the cluster.

### 🏗️ Architecture and Technical Features
* **Modular Architecture via Git Submodules:** Decouples the infrastructure provisioning layer (`kvm-cloudinit-automation`) from the configuration management layer (`3-automation`), promoting code reuse and maintainability.
* **Dynamic Inventory Generation in Python:** The `generate_inventory.py` script parses the raw IP list generated by the provisioner (`1-provisioning/output/ips_list`) and dynamically builds a structured YAML inventory (`3-automation/inventory/hosts.yaml`) ready for Ansible.
* **Isolated SSH Security (Local `known_hosts`):** The `main.sh` orchestrator scans public host keys from the newly created nodes via `ssh-keyscan` and stores them in an isolated `known_hosts` file inside the project directory, avoiding pollution of the user's `~/.ssh/known_hosts` or disabling host key verification (`StrictHostKeyChecking`).
* **Idempotent Ansible Roles:**
  * `os_setup`: Prepares the base operating system with essential utilities (`tar`, `iproute`).
  * `security_hardening`: Applies DevSecOps practices to the operating system before exposing services — validates SSH key presence before disabling password and `root` logins (`00-hardening.conf`), configures brute-force protection with `fail2ban` (`systemd` backend), and enables unattended security updates via `dnf-automatic`.
  * `docker_install`: Removes conflicting packages (Podman/Buildah), configures the official Docker CE repository and installs Docker Engine.
  * `swarm_cluster`: Configures firewall rules (`firewalld`) for management, discovery, and overlay network ports (`2377/tcp`, `7946/tcp`, `7946/udp`, `4789/udp`), initializes the cluster on the primary manager node, and automatically joins secondary nodes using tokens retrieved at runtime.
  * `registry_deploy`: Configures the Docker daemon to support local private registries (`daemon.json`), opens the registry port in the firewall, and deploys a persistent Docker Registry service into the Swarm cluster.
  * `app_deploy`: Builds a Go web application via multi-stage Docker build, pushes the image to the local private registry, deploys a multi-container stack over an overlay network (`webapp`, `nginx` as reverse proxy, and `redis`) with rolling updates, and prunes dangling images.
  * `monitoring_deploy`: Opens web UI ports in the firewall (`3000/tcp` and `9090/tcp`), deploys an observability stack into Swarm with **Prometheus**, **Grafana** (auto-provisioned datasource), and **Node Exporter** running in `global` mode with DNS service discovery (`dns_sd_configs`) and hash-versioned Swarm `configs`.

### 🛠️ Environment Prerequisites
* **Operating System:** Linux with KVM virtualization support (tested on Debian / Ubuntu / RHEL / Rocky Linux / AlmaLinux / Fedora).
* **Privileges:** Administrative access (`sudo`).
* **SSH Key:** An existing public key in `~/.ssh/` (used by the KVM submodule for passwordless node access).
* **Packages automatically installed by bootstrap scripts:** `python3`, `python3-pip`, `ansible`, `sshpass` (in addition to KVM/Libvirt dependencies managed by the submodule).

### 📂 Project Structure
```text
📁 ansible-docker-swarm-cluster/
├── ⚡ main.sh
├── 📄 README.md
├── 🔗 kvm-cloudinit-automation/          # Git Submodule (Provisioning Layer)
└── 📁 3-automation/
    ├── ⚡ 0-bootstrap_host.sh
    ├── ⚙️ ansible.cfg
    ├── 🐍 generate_inventory.py
    ├── 📜 site.yml
    ├── 📝 ansible-execution.log          # (generated after execution)
    ├── 🔐 known_hosts                    # (generated after execution)
    ├── 📁 group_vars/
    │   └── ⚙️ all.yml
    ├── 📁 inventory/
    │   └── 📋 hosts.yaml                 # (generated after execution)
    └── 📁 roles/
        ├── 📁 os_setup/
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 security_hardening/
        │   ├── 📁 defaults/
        │   │   └── 📄 main.yml
        │   ├── 📁 handlers/
        │   │   └── 📄 main.yml
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 docker_install/
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 swarm_cluster/
        │   └── 📁 tasks/
        │       └── 📄 main.yml
        ├── 📁 registry_deploy/
        │   ├── 📁 handlers/
        │   │   └── 📄 main.yml
        │   ├── 📁 tasks/
        │   │   └── 📄 main.yml
        │   └── 📁 templates/
        │       ├── 🧩 daemon.json.j2
        │       └── 🧩 docker-compose-registry.yml.j2
        ├── 📁 app_deploy/
        │   ├── 📁 tasks/
        │   │   └── 📄 main.yml
        │   └── 📁 templates/
        │       └── 🧩 docker-compose-app.yml.j2
        └── 📁 monitoring_deploy/
            ├── 📁 tasks/
            │   └── 📄 main.yml
            └── 📁 templates/
                ├── 🧩 docker-compose-monitoring.yml.j2
                └── 🧩 prometheus.yml.j2
```

### 🚀 How to Use
1. Clone the repository including the infrastructure submodule:
   ```bash
   git clone --recurse-submodules https://github.com/matheusmcaguiar/ansible-docker-swarm-cluster.git
   ```
   > ℹ️ **Note:** If you already cloned the repository without the `--recurse-submodules` flag, initialize the submodule manually with:
   > ```bash
   > git submodule update --init --recursive
   > ```

2. Execute the main orchestrator from the project root:
   ```bash
   cd ansible-docker-swarm-cluster
   sudo ./main.sh
   ```
   The script will sequentially execute:
   1. VM provisioning via `kvm-cloudinit-automation/main.sh` (prompts for the VM user password on the first run).
   2. Ansible dependency installation on the control host (`0-bootstrap_host.sh`).
   3. Dynamic inventory generation (`generate_inventory.py`).
   4. Node SSH host key registration into the isolated `known_hosts` file.
   5. Execution of the `site.yml` playbook to configure the Docker Swarm cluster.

3. Validate the cluster by accessing any of the manager nodes via SSH:
   ```bash
   ssh sysadmin@<MANAGER_NODE_IP>
   docker node ls
   ```
   Expected output (example with 3 manager nodes):
   ```text
   ID                            HOSTNAME   STATUS    AVAILABILITY   MANAGER STATUS   ENGINE VERSION
   j1ypv89uwqq23o8o09nyw6wbe *   lab-1      Ready     Active         Reachable        29.10.1
   etlepgdayfme9pcm5922an1s9     lab-2      Ready     Active         Reachable        29.10.1
   prwenanfr8u0sj07zx60m1y0j     lab-3      Ready     Active         Leader           29.10.1
   ```
4. Access the deployed cluster services via browser or `curl` using any node IP (routed via *Swarm Routing Mesh*):
   * **Reverse Proxy (Nginx) forwarding for Web Application (Go):** `http://<NODE_IP>:80`
   * **Prometheus:** `http://<NODE_IP>:9090`
5. Access the Grafana service using the first node IP:
   * **Grafana:** `http://<NODE_1_IP>:3000` (default credentials: `admin` / `admin`)

### 🧹 Environment Cleanup
To destroy the created virtual machines and reset the lab environment, use the lifecycle management commands from the submodule:
```bash
# Removes only the lab VMs (keeps the base image intact)
sudo kvm-cloudinit-automation/1-provisioning/vm_create.sh demolish

# Removes the VMs, the master Backing File, and the virtual network
sudo kvm-cloudinit-automation/1-provisioning/vm_create.sh annihilate
```

### 🗺️ Project Roadmap
* [x] **Phase 1:** Automated provisioning via KVM submodule, dynamic inventory, and HA Docker Swarm cluster initialization.
* [x] **Phase 2:** Operating system and SSH security hardening (`security_hardening`).
* [x] **Phase 3:** Local private Registry and distributed application deployment (`registry_deploy` & `app_deploy`).
* [x] **Phase 4:** Metrics monitoring and observability stack with Prometheus and Grafana (`monitoring_deploy`).

---

**Author:** Matheus Aguiar  
**Contact:** matheus.mc.aguiar@gmail.com  
**Focus:** Infrastructure as Code (IaC) | Linux Systems Engineering