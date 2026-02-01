# Dockerfile for converting Hugging Face models to Qualcomm NPU format
# Alternative version: Place QNN SDK manually in ./qnn-sdk/ directory before building
# Usage:
#   # Option 1: Download automatically (may require Qualcomm credentials)
#   docker build -t qnn-converter .
#
#   # Option 2: Manual placement (recommended for reliability)
#   # 1. Download QNN SDK from Qualcomm manually
#   # 2. Place the zip file in ./qnn-sdk/qnn.zip
#   # 3. Build: docker build -f Dockerfile.manual-sdk -t qnn-converter .

FROM ubuntu:24.04

# Prevent interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Set working directory
WORKDIR /workspace

# Build argument for QNN SDK version (can be overridden at build time)
ARG QNN_VERSION=2.35.0.250530
ARG USE_LOCAL_SDK=false

# Install system dependencies
RUN apt-get update && apt-get install -y \
    software-properties-common \
    build-essential \
    wget \
    curl \
    git \
    unzip 

RUN add-apt-repository ppa:deadsnakes/ppa && \
    apt-get update && \
    apt-get install -y \
    python3.10 \
    python3.10-venv \
    && rm -rf /var/lib/apt/lists/*

RUN curl -sS https://bootstrap.pypa.io/get-pip.py | python3.10

# Create symbolic links for python
RUN ln -sf /usr/bin/python3.10 /usr/bin/python && \
    ln -sf /usr/bin/python3.10 /usr/bin/python3

# Upgrade pip
RUN python -m pip install --no-cache-dir --upgrade pip

# Install Olive and dependencies
RUN echo "Installing Python packages..." && \
    pip install --no-cache-dir \
    "olive-ai[auto-opt]==0.11.0" \
    huggingface_hub \
    "transformers==4.5.7" \
    "transformers==2.10.0" \
    onnxruntime \
    "optimum[exporters,onnxruntime]" \
    accelerate \
    onnx && \
    echo "Python packages installed successfully"

# Create QNN SDK directory
RUN mkdir -p /opt/qualcomm

RUN echo "Downloading QNN SDK version ${QNN_VERSION}..." && \
    cd /opt/qualcomm && \
    wget --progress=dot:giga \
         --timeout=300 \
         --tries=3 \
         --continue \
         "https://softwarecenter.qualcomm.com/api/download/software/sdks/Qualcomm_AI_Runtime_Community/All/${QNN_VERSION}/v${QNN_VERSION}.zip" \
         -O qnn-sdk.zip || \
    (echo "ERROR: Failed to download QNN SDK." && \
    echo "Please download manually from Qualcomm Software Center and place in ./qnn-sdk/qnn.zip" && \
    echo "Then rebuild with: docker build -t qnn-converter ." && \
    exit 1);

# Extract QNN SDK
RUN cd /opt/qualcomm && \
    echo "File size: $(du -h qnn-sdk.zip | cut -f1)" && \
    echo "Extracting QNN SDK..." && \
    unzip -q qnn-sdk.zip && \
    rm qnn-sdk.zip && \
    echo "QNN SDK extracted successfully" && \
    echo "Contents of /opt/qualcomm:" && \
    ls -la /opt/qualcomm

# Find and set QNN SDK root dynamically with verification
RUN QNN_PATH=$(find /opt/qualcomm -type d -path "*/qairt/*" -name "lib" | head -1 | sed 's|/lib$||') && \
    if [ -z "$QNN_PATH" ]; then \
        echo "ERROR: QNN SDK path not found after extraction!" && \
        echo "Directory structure:" && \
        find /opt/qualcomm -type d && \
        exit 1; \
    fi && \
    echo "export QNN_SDK_ROOT=${QNN_PATH}" >> /etc/environment && \
    echo "QNN SDK found at: ${QNN_PATH}" && \
    ln -sf ${QNN_PATH} /opt/qualcomm/qairt/${QNN_VERSION}

# Set QNN SDK environment variables
ENV QNN_SDK_ROOT=/opt/qualcomm/qairt/${QNN_VERSION}
ENV LD_LIBRARY_PATH=$QNN_SDK_ROOT/lib/x86_64-linux-clang/:$LD_LIBRARY_PATH
ENV PATH=$QNN_SDK_ROOT/bin:$PATH

# Verify QNN SDK installation
RUN echo "Verifying QNN SDK installation..." && \
    ls -la ${QNN_SDK_ROOT} && \
    echo "QNN SDK verification complete"

# Environment variables with defaults
ENV MODEL_NAME=Qwen/Qwen2.5-7B-Instruct
ENV OUTPUT_DIR=.
ENV OUTPUT_NAME=converted_model
ENV CACHE_DIR=.cache
ENV PRECISION=int4
ENV DEVICE=npu
ENV PROVIDER=QNNExecutionProvider
ENV HF_TOKEN=""
ENV TRUST_REMOTE_CODE=true
ENV LOG_LEVEL=1
ENV AGGRESSIVE_CLEANUP=false

# Copy conversion script to /usr/local/bin (not in workspace)
COPY convert_model.sh /usr/local/bin/convert_model.sh
RUN chmod +x /usr/local/bin/convert_model.sh

# Set entrypoint
ENTRYPOINT ["/usr/local/bin/convert_model.sh"]