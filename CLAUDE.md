# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is an Ansible automation project for setting up a high-performance AI server configured for dual GPU inference and massive RAG workloads. The system is designed for Ubuntu 24.04 with a specific ZFS storage layout and includes components for vLLM, Ollama, RAG ingestion, and monitoring.

## Architecture and Structure

The project uses Ansible playbooks with a role-based structure:
- `site.yml`: Main playbook that orchestrates all roles
- `inventory/hosts.ini`: Defines target hosts (currently localhost)
- `group_vars/all.yml`: Global configuration variables
- Roles:
  - `host_setup`: ZFS pools, network configuration, dev tools, NVIDIA drivers
  - `common`: Docker setup with NVIDIA container toolkit
  - `vllm`: vLLM container deployment with dual GPU support
  - `ollama`: Ollama container deployment with model pulling
  - `rag`: Open WebUI RAG system with data directories and volume mounts
  - `monitoring`: Prometheus, Grafana, and GPU metrics monitoring

## Key Components

### Storage Layout (The Olympian Layout)
- **zeus**: 1x 4TB SSD for root system (`/`)
- **hermes**: 2x 4TB NVME mirror for active data (Docker root, models) (`/mnt/hermes`)
- **artemis**: 1x 2TB NVME for vector DB / build cache (`/mnt/artemis`)
- **athena**: 1x 4TB NVME for model sandbox / datasets (`/mnt/athena`)
- **hades**: 1x 8TB HDD for archives / backups (`/mnt/hades`)

### Services
- **vLLM**: Qwen2.5-Coder-32B-Instruct-AWQ with tensor parallel 2
- **Ollama**: Qwen2.5-Coder-32B and 7B for localized inference
- **RAG**: Open WebUI with PDF, Word, and Code ingestion
- **Monitoring**: Prometheus, Grafana, and GPU metrics (DCGM exporter)

## Development Workflow

### Running Playbooks
To deploy the configuration:
```bash
ansible-playbook -i inventory/hosts.ini site.yml --ask-become-pass
```

### Configuration
Before running, configure `group_vars/all.yml` with your exact disk names. The current configuration assumes specific NVME disk identifiers.

### Access Points
- **Frontend**: `http://10.0.1.105:3000`
- **Grafana**: `http://10.0.1.105:3001` (User/Pass: admin/admin)
- **Prometheus**: `http://10.0.1.105:9090`
- **Ollama API**: `http://10.0.1.105:11434`
- **vLLM API**: `http://10.0.1.105:8000`
- **GPU Metrics (DCGM)**: Port 9400

## Key Files and Directories

- `site.yml`: Main playbook entry point
- `inventory/hosts.ini`: Target host definitions
- `group_vars/all.yml`: Global configuration variables
- `roles/*`: Individual Ansible roles for each component
- `README.md`: Project overview and usage instructions

## Special Notes

This setup is optimized for Ubuntu 24.04 with NVIDIA drivers (v560) and assumes dual GPU configuration. The ZFS pools are created using specific disk identifiers. The system is designed for high-performance AI workloads with dedicated storage for different components.