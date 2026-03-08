# Olympus AI Node Deployment Guide

## Overview
This guide explains how to create and deploy the Olympus AI node system using the Ansible playbooks and ISO creation scripts provided in this repository.

## Prerequisites

### Hardware Requirements
- Ubuntu 24.04 system with dual GPU (NVIDIA)
- Specific disk layout for ZFS storage:
  - zeus: 1x 4TB SSD for root system
  - hermes: 2x 4TB NVME mirror for active data
  - artemis: 1x 2TB NVME for vector DB/cache
  - athena: 1x 4TB NVME for model sandbox/datasets
  - hades: 1x 8TB HDD for archives/backups
  - poseidon: 1x 4TB SSD for additional storage

### Software Requirements
- Ansible 2.10+
- Python 3.8+
- Git
- Access to the repository files

## Step 1: Create Bootable ISO

### Using the ISO Creation Scripts

1. **Ensure you have the required tools installed**:
   ```bash
   # On Ubuntu/Debian
   sudo apt-get update && sudo apt-get install p7zip-full xorriso curl

   # On macOS
   brew install p7zip xorriso
   ```

2. **Run the ISO creation script**:
   ```bash
   ./create_iso.sh
   ```

   This will:
   - Download Ubuntu 24.04.1 Server ISO if needed
   - Extract the ISO contents
   - Inject the autoinstall configuration
   - Modify GRUB to enable autoinstall
   - Create the final ISO named `olympus-autoinstall.iso`

3. **Flash the ISO to USB drive**:
   - **For macOS**:
     ```bash
     ./make_ubuntu_usb_macos.sh
     ```
   - **For Linux**:
     ```bash
     ./mk_usb.sh -d /dev/sdX  # Replace X with your USB device letter
     ```

## Step 2: Prepare Target System

1. **Boot from the created USB drive**
2. **The system will automatically install with the configured settings**
3. **After installation, the system will reboot and be ready for Ansible deployment**

## Step 3: Deploy with Ansible

### Configure Inventory

Ensure the inventory file (`inventory/hosts.ini`) is correct:
```ini
[ai_server]
localhost ansible_connection=local
```

### Run the Playbook

1. **Navigate to the repository directory**:
   ```bash
   cd /path/to/anisible-rag-template
   ```

2. **Run the main playbook**:
   ```bash
   ansible-playbook -i inventory/hosts.ini site.yml --ask-become-pass
   ```

   The `--ask-become-pass` flag will prompt for the sudo password needed for system-level operations.

### Playbook Structure

The playbook will execute the following roles in order:
1. **host_setup**: Sets up ZFS pools, network configuration, dev tools, and NVIDIA drivers
2. **common**: Installs Docker with NVIDIA container toolkit
3. **vllm**: Deploys vLLM container with Qwen2.5-Coder-32B-Instruct-AWQ
4. **ollama**: Deploys Ollama container with specified models
5. **rag**: Sets up Open WebUI RAG system with data directories
6. **monitoring**: Installs Prometheus, Grafana, and GPU metrics monitoring

## Configuration Customization

### Modify Storage Layout
Edit `group_vars/all.yml` to match your actual disk identifiers:
```yaml
zfs_pools:
  - name: "hermes"
    type: "mirror"
    disks:
      - "nvme-INTEL_SSDPE2KX040T8_PHLJ242004EA4P0VGN"
      - "nvme-INTEL_SSDPE2KX040T8_PHLJ242004234P0VGN"
  # ... additional pools
```

### Adjust Model Configurations
Modify model settings in `group_vars/all.yml`:
```yaml
# vLLM Config (SOTA)
vllm_image: "vllm/vllm-openai:latest"
vllm_model: "Qwen/Qwen2.5-Coder-32B-Instruct-AWQ"
vllm_port: 8000
vllm_gpus: '"device=0,1"'

# Ollama Config
ollama_image: "ollama/ollama:latest"
ollama_port: 11434
ollama_models:
  - "qwen2.5-coder:32b"
  - "qwen2.5-coder:7b"
  - "llama3.1:latest"
```

## Access Points

After deployment, the system will be accessible at:
- **Frontend**: `http://10.0.1.105:3000`
- **Grafana**: `http://10.0.1.105:3001` (User/Pass: admin/admin)
- **Prometheus**: `http://10.0.1.105:9090`
- **Ollama API**: `http://10.0.1.105:11434`
- **vLLM API**: `http://10.0.1.105:8000`
- **GPU Metrics (DCGM)**: Port 9400

## Troubleshooting

### Common Issues
1. **Disk identifier mismatches**: Ensure disk identifiers in `group_vars/all.yml` match your actual hardware
2. **Network configuration**: Verify management interface name in `group_vars/all.yml`
3. **GPU drivers**: Ensure NVIDIA drivers are properly installed (automated via Ansible)
4. **Docker connectivity**: Verify Docker daemon is running and accessible

### Running Specific Roles
To run individual roles for debugging:
```bash
ansible-playbook -i inventory/hosts.ini site.yml --tags "vllm" --ask-become-pass
```

## Security Considerations

1. **Default Password**: The default password in `user-data` is `$6$exDY1SdbMBRbe6S.pGptV73U6S.pGptV73U` (which equals "ubuntu")
2. **SSH Access**: SSH is enabled with password authentication for initial setup
3. **Firewall**: Ensure appropriate firewall rules are in place for your network
4. **Regular Updates**: Keep the system updated with security patches

## System Requirements

- Minimum 32GB RAM for effective AI workloads
- Dual GPU with sufficient VRAM (recommended: 2x RTX 4090 or equivalent)
- 100GB+ SSD for system and Docker containers
- 1TB+ NVME for ZFS storage pools