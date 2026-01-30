# Dockerfile
# Container with OpenTofu and Ansible for model conversion workflow

FROM ubuntu:24.04

# Prevent interactive prompts
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies
RUN apt-get update && apt-get install -y \
    curl \
    wget \
    unzip \
    git \
    python3 \
    python3-pip \
    openssh-client \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install OpenTofu
RUN curl --proto '=https' --tlsv1.2 -fsSL https://get.opentofu.org/install-opentofu.sh -o install-opentofu.sh \
    && chmod +x install-opentofu.sh \
    && ./install-opentofu.sh --install-method standalone \
    && rm -f install-opentofu.sh

# Install Ansible and required Python packages
RUN pip3 install --no-cache-dir --break-system-packages \
    ansible>=8.0.0 \
    requests>=2.31.0 \
    cryptography>=41.0.0 \
    podman

# Install Ansible collections
COPY ansible/requirements.yml /tmp/requirements.yml
RUN ansible-galaxy collection install -r /tmp/requirements.yml

# Create working directories
RUN mkdir -p /workspace/ansible /workspace/terraform

# Set working directory
WORKDIR /workspace

# Default command
CMD ["/bin/bash"]