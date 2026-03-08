# Olympus AI RAG Platform (Ubuntu 24.04)

High-performance AI server configured for dual GPU inference and massive RAG workloads.

## Hardware Optimization: "The Olympian Layout"

| ZFS Pool | Drive(s) | Role | Mount Point |
| :--- | :--- | :--- | :--- |
| **zeus** | 1x 4TB SSD | Root System | `/` |
| **hermes** | 2x 4TB NVME (Mirror) | Active Data (Docker root, models) | `/mnt/hermes` |
| **artemis** | 1x 2TB NVME | Vector DB / Build Cache | `/mnt/artemis` |
| **athena** | 1x 4TB NVME | Model Sandbox / Datasets | `/mnt/athena` |
| **hades** | 1x 8TB HDD | Archives / Backups | `/mnt/hades` |

## Components
- **vLLM**: `Qwen2.5-Coder-32B-Instruct-AWQ` (Tensor Parallel 2).
- **Ollama**: `Qwen2.5-Coder-32B` and `7B` for localized inference.
- **RAG**: Open WebUI with **PDF, Word, and Code** ingestion.
- **Dev**: Native Rustup, Go, Python, and Bash toolchains.

## Networking
- **Host IP**: `10.0.1.105`
- **20GbE Interface**: MTU 9000 (Jumbo Frames) for high-speed RAG data transfer.

## Usage
1.  Configure `group_vars/all.yml` with your exact disk names (e.g., `nvme0n1`).
2.  Deploy:
    ```bash
    ansible-playbook -i inventory/hosts.ini site.yml --ask-become-pass
    ```

## Access
- **Frontend**: `http://10.0.1.105:3000`
- **Grafana**: `http://10.0.1.105:3001` (User/Pass: admin/admin)
- **Prometheus**: `http://10.0.1.105:9090`
- **Ollama API**: `http://10.0.1.105:11434`
- **vLLM API**: `http://10.0.1.105:8000`
- **GPU Metrics (DCGM)**: Port 9400
