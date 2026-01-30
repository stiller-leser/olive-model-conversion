# Docker-based QNN Model Conversion Guide

This guide shows you how to use the Docker container to convert Hugging Face models for Qualcomm NPU.

## Files Needed

Make sure you have these files in the same directory:
1. `Dockerfile` - The Docker build configuration
2. `convert_model.sh` - The conversion script

## Prerequisites

### Hugging Face Account and Token

Some models (like Llama, Mistral, etc.) require authentication with Hugging Face.

#### Creating a Hugging Face Token

1. **Create an account** at https://huggingface.co/join if you don't have one

2. **Generate an access token:**
   - Go to https://huggingface.co/settings/tokens
   - Click "New token"
   - Give it a name (e.g., "model-conversion")
   - Select token type: **"Read"** (sufficient for downloading models)
   - Click "Generate token"
   - **Copy the token** (starts with `hf_...`) - you won't see it again!

3. **Request access to gated models** (if needed):
   - Visit the model page (e.g., https://huggingface.co/meta-llama/Llama-3.1-8B-Instruct)
   - Click "Request access" or "Agree and access repository"
   - Wait for approval (can be instant or take a few hours/days)

#### Token Permissions Required

For model conversion, you only need:
- ✅ **Read access** - to download model files
- ❌ **Write access** - NOT needed
- ❌ **Inference API** - NOT needed

**Security Note:** Use a "Read" token (not "Write") to minimize security risks.

#### Using Your Token

```bash
# Linux/Mac - Export as environment variable
export HF_TOKEN=hf_your_token_here

# Windows PowerShell
$env:HF_TOKEN="hf_your_token_here"

# Then run Docker with the token
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=meta-llama/Llama-3.1-8B-Instruct \
  -e HF_TOKEN=$HF_TOKEN \
  qnn-converter
```

**Tip:** Store your token securely. Don't commit it to git or share it publicly!

## Quick Start

### 1. Build the Docker Image

**With default QNN SDK version (2.35.0.250530):**
```bash
# Docker
docker build -t qnn-converter .

# Podman
podman build -t qnn-converter .
```

**With a specific QNN SDK version:**
```bash
# Docker
docker build --build-arg QNN_VERSION=2.39.0.241219 -t qnn-converter .

# Podman
podman build --build-arg QNN_VERSION=2.39.0.241219 -t qnn-converter .
```

**Build time:** ~10-15 minutes (one-time setup)

**Finding the latest version:**
- Check: https://github.com/quic/qidk for community versions
- Or: https://qpm.qualcomm.com/ for official versions (requires account)

### 2. Run Conversion (Output to Current Directory)

**Docker:**
```bash
# The converted model will be saved in your current directory
docker run -v $(pwd):/workspace qnn-converter
```

**Podman:**
```bash
# Note the :z flag for proper volume permissions
podman run -v $(pwd):/workspace:z qnn-converter
```

This creates a `converted_model` folder in your current directory.

### 3. Run Conversion with Custom Model

**Docker:**
```bash
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-Coder-7B-Instruct \
  -e OUTPUT_NAME=qwen-coder \
  qnn-converter
```

**Podman:**
```bash
podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-Coder-7B-Instruct \
  -e OUTPUT_NAME=qwen-coder \
  qnn-converter
```

This creates a `qwen-coder` folder in your current directory.

---

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `MODEL_NAME` | `Qwen/Qwen2.5-7B-Instruct` | Hugging Face model ID or local path |
| `OUTPUT_DIR` | `.` | Output directory (defaults to workspace root) |
| `OUTPUT_NAME` | `converted_model` | Name of the output folder |
| `CACHE_DIR` | `.cache` | Directory to cache downloaded models (persistent across runs) |
| `PRECISION` | `int4` | Quantization precision (`int4`, `int8`, `fp16`) |
| `DEVICE` | `npu` | Target device (`npu`, `cpu`, `gpu`) |
| `PROVIDER` | `QNNExecutionProvider` | Execution provider |
| `HF_TOKEN` | (empty) | Hugging Face authentication token |
| `TRUST_REMOTE_CODE` | `true` | Trust remote code from model |
| `CREATE_INFERENCE_TEMPLATE` | (empty) | Set to `true` to generate inference config |
| `LOG_LEVEL` | `1` | Logging verbosity (0-3) |
| `AGGRESSIVE_CLEANUP` | `false` | Set to `true` for aggressive memory cleanup between stages |

---

## Docker vs Podman

This guide works with both Docker and Podman. The main differences:

| Aspect | Docker | Podman |
|--------|--------|--------|
| **Installation** | Requires Docker Desktop or Docker Engine | `sudo apt install podman` |
| **Daemon** | Requires background daemon | Daemonless (no background service) |
| **Root access** | Usually requires sudo or user in docker group | Rootless by default |
| **Volume mounts** | `-v $(pwd):/workspace` | `-v $(pwd):/workspace:z` |
| **Command syntax** | `docker ...` | `podman ...` (drop-in replacement) |

### Key Difference: Volume Permissions

**Podman requires the `:z` or `:Z` flag on volume mounts:**

```bash
# Docker - works without flags
docker run -v $(pwd):/workspace qnn-converter

# Podman - needs :z flag for shared volumes
podman run -v $(pwd):/workspace:z qnn-converter

# Or :Z for private volumes (more restrictive)
podman run -v $(pwd):/workspace:Z qnn-converter
```

**What the flags mean:**
- `:z` - Shared volume (multiple containers can access) - **recommended**
- `:Z` - Private volume (only this container can access)

**Without these flags, you'll get:** `Error: crun: open executable: Permission denied`

### Which Should You Use?

- **Docker**: If you already have Docker installed, easier for beginners
- **Podman**: Better security (rootless), no daemon, fully compatible with Docker commands

---

## Usage Examples

### Example 1: Convert Qwen2.5-7B with Inference Template

**Docker:**
```bash
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25-7b \
  -e CREATE_INFERENCE_TEMPLATE=true \
  qnn-converter
```

**Podman:**
```bash
podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25-7b \
  -e CREATE_INFERENCE_TEMPLATE=true \
  qnn-converter
```

Result: `./qwen25-7b/` folder in your current directory

**Using Persistent Cache (Recommended):**

To avoid re-downloading models if conversion fails, use a persistent cache directory:

```bash
# Create a cache directory
mkdir -p model-cache

# Docker
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25-7b \
  -e CACHE_DIR=model-cache \
  -e CREATE_INFERENCE_TEMPLATE=true \
  qnn-converter

# Podman
podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25-7b \
  -e CACHE_DIR=model-cache \
  -e CREATE_INFERENCE_TEMPLATE=true \
  qnn-converter
```

**Benefits of using cache:**
- ✅ Model downloads only once
- ✅ If conversion fails, retry uses cached model (no re-download)
- ✅ Convert same model with different settings without re-downloading
- ✅ Can be shared across multiple conversions

---

## Memory Management

### For Systems with Limited RAM (16-24GB)

Use aggressive memory cleanup between stages:

**Docker:**
```bash
docker run --privileged \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25-7b \
  -e CACHE_DIR=model-cache \
  -e AGGRESSIVE_CLEANUP=true \
  qnn-converter
```

**Podman:**
```bash
podman run --privileged \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25-7b \
  -e CACHE_DIR=model-cache \
  -e AGGRESSIVE_CLEANUP=true \
  qnn-converter
```

**What aggressive cleanup does:**
- Clears Python cache after each stage
- Drops filesystem caches (requires `--privileged`)
- Forces garbage collection
- Removes temporary Hugging Face files
- Compacts memory

### Set Memory Limits

Prevent the container from using all system memory:

**Docker:**
```bash
docker run \
  --memory=20g \
  --memory-swap=28g \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e AGGRESSIVE_CLEANUP=true \
  qnn-converter
```

**Podman:**
```bash
podman run \
  --memory=20g \
  --memory-swap=28g \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e AGGRESSIVE_CLEANUP=true \
  qnn-converter
```

### Monitor Memory During Conversion

In another terminal:

```bash
# Watch memory usage
watch -n 5 free -h

# Or monitor container specifically
podman stats

# If memory gets critical on the host (outside container):
sudo sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'
```

### Memory Requirements by Model Size

| Model Size | Minimum RAM | Recommended RAM | With Swap |
|------------|-------------|-----------------|-----------|
| 1B params  | 8 GB        | 12 GB          | 16 GB     |
| 7B params  | 16 GB       | 24 GB          | 32 GB     |
| 13B params | 24 GB       | 32 GB          | 48 GB     |
| 14B params | 24 GB       | 32 GB          | 48 GB     |

**Your Snapdragon X Elite with 32GB should handle 7B models comfortably, and 14B models with aggressive cleanup enabled.**

### Example 2: Convert with Hugging Face Authentication

For gated models (like Llama):

**Step 1: Get your token from https://huggingface.co/settings/tokens**

**Step 2: Request access to the model at the model's page**

**Step 3: Run conversion with token:**

```bash
# Linux/Mac
export HF_TOKEN=hf_your_token_here
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct \
  -e OUTPUT_NAME=llama-3.1-8b \
  -e HF_TOKEN=$HF_TOKEN \
  -e CREATE_INFERENCE_TEMPLATE=true \
  qnn-converter

# Windows PowerShell
$env:HF_TOKEN="hf_your_token_here"
docker run `
  -v ${PWD}:/workspace `
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct `
  -e OUTPUT_NAME=llama-3.1-8b `
  -e HF_TOKEN=$env:HF_TOKEN `
  -e CREATE_INFERENCE_TEMPLATE=true `
  qnn-converter
```

Result: `./llama-3.1-8b/` folder in your current directory

**Common gated models requiring tokens:**
- Meta Llama models (`meta-llama/...`)
- Mistral models (some variants)
- Gemma models (`google/gemma-...`)

**Models NOT requiring tokens:**
- Qwen models (`Qwen/...`)
- DeepSeek models (`deepseek-ai/...`)
- Phi models (`microsoft/phi-...`)

### Example 3: Convert with INT8 Precision

**Docker:**
```bash
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-Coder-7B-Instruct \
  -e OUTPUT_NAME=qwen-coder-int8 \
  -e PRECISION=int8 \
  qnn-converter
```

**Podman:**
```bash
podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-Coder-7B-Instruct \
  -e OUTPUT_NAME=qwen-coder-int8 \
  -e PRECISION=int8 \
  qnn-converter
```

Result: `./qwen-coder-int8/` folder in your current directory

### Example 4: Convert to Subdirectory

**Docker:**
```bash
# Create a models directory
mkdir -p models

docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_DIR=models \
  -e OUTPUT_NAME=qwen25 \
  qnn-converter
```

**Podman:**
```bash
# Create a models directory
mkdir -p models

podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_DIR=models \
  -e OUTPUT_NAME=qwen25 \
  qnn-converter
```

Result: `./models/qwen25/` folder

### Example 5: Multiple Models in Batch

Create a script to convert multiple models:

**For Docker:**
```bash
#!/bin/bash

MODELS=(
  "Qwen/Qwen2.5-7B-Instruct:qwen25-7b"
  "Qwen/Qwen2.5-Coder-7B-Instruct:qwen-coder-7b"
  "meta-llama/Meta-Llama-3.1-8B-Instruct:llama-3.1-8b"
)

for MODEL_SPEC in "${MODELS[@]}"; do
  MODEL_NAME=$(echo $MODEL_SPEC | cut -d':' -f1)
  OUTPUT_NAME=$(echo $MODEL_SPEC | cut -d':' -f2)
  
  echo "Converting $MODEL_NAME to $OUTPUT_NAME..."
  
  docker run \
    -v $(pwd):/workspace \
    -e MODEL_NAME=$MODEL_NAME \
    -e OUTPUT_NAME=$OUTPUT_NAME \
    -e HF_TOKEN=$HF_TOKEN \
    -e CREATE_INFERENCE_TEMPLATE=true \
    qnn-converter
    
  echo "Completed: $OUTPUT_NAME"
  echo "---"
done
```

**For Podman:**
```bash
#!/bin/bash

MODELS=(
  "Qwen/Qwen2.5-7B-Instruct:qwen25-7b"
  "Qwen/Qwen2.5-Coder-7B-Instruct:qwen-coder-7b"
)

for MODEL_SPEC in "${MODELS[@]}"; do
  MODEL_NAME=$(echo $MODEL_SPEC | cut -d':' -f1)
  OUTPUT_NAME=$(echo $MODEL_SPEC | cut -d':' -f2)
  
  echo "Converting $MODEL_NAME to $OUTPUT_NAME..."
  
  podman run \
    -v $(pwd):/workspace:z \
    -e MODEL_NAME=$MODEL_NAME \
    -e OUTPUT_NAME=$OUTPUT_NAME \
    -e HF_TOKEN=$HF_TOKEN \
    -e CREATE_INFERENCE_TEMPLATE=true \
    qnn-converter
    
  echo "Completed: $OUTPUT_NAME"
  echo "---"
done
```

Result: `./qwen25-7b/`, `./qwen-coder-7b/`, `./llama-3.1-8b/` folders

---

## PowerShell Usage (Windows)

### Basic Conversion

```powershell
docker run -v ${PWD}:/workspace qnn-converter
```

Result: `.\converted_model\` folder in current directory

### With Custom Model

```powershell
docker run `
  -v ${PWD}:/workspace `
  -e MODEL_NAME=Qwen/Qwen2.5-Coder-7B-Instruct `
  -e OUTPUT_NAME=qwen-coder `
  -e CREATE_INFERENCE_TEMPLATE=true `
  qnn-converter
```

Result: `.\qwen-coder\` folder in current directory

### With Hugging Face Token

```powershell
docker run `
  -v ${PWD}:/workspace `
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct `
  -e OUTPUT_NAME=llama-8b `
  -e HF_TOKEN=$env:HF_TOKEN `
  qnn-converter
```

Result: `.\llama-8b\` folder in current directory

---

## Output Structure

After conversion, your current directory will contain:

```
your-project/
├── qwen25-7b/              # Or whatever you named it
│   └── model/
│       ├── model.onnx                  # Converted ONNX model
│       ├── model.onnx.data             # Model weights
│       ├── genai_config.json           # Generation configuration
│       ├── inference_model.json        # Chat template (if created)
│       └── [other QNN artifacts]
└── [your other files]
```

---

## Troubleshooting

### Issue: "Permission denied" when writing to output directory

**Docker Solution:** Ensure your current directory has write permissions, or specify a different output directory:

```bash
# Create and use a specific output directory
mkdir -p converted-models
docker run \
  -v $(pwd):/workspace \
  -e OUTPUT_DIR=converted-models \
  -e OUTPUT_NAME=my-model \
  qnn-converter
```

**Podman Solution:** Add the `:z` flag to the volume mount:

```bash
# The :z flag is critical for Podman
podman run \
  -v $(pwd):/workspace:z \
  -e OUTPUT_NAME=my-model \
  qnn-converter
```

**Common Podman error:**
```
Error: crun: open executable: Permission denied: OCI permission denied
```

**Fix:** Always use `:z` or `:Z` flag with Podman volume mounts:
- `:z` - for shared volumes (recommended)
- `:Z` - for private volumes (more restrictive)

### Issue: Docker build fails downloading QNN SDK

**Solution 1:** Specify a known working version:

```bash
# Docker
docker build --build-arg QNN_VERSION=2.35.0.250530 -t qnn-converter .

# Podman
podman build --build-arg QNN_VERSION=2.35.0.250530 -t qnn-converter .
```

**Solution 2:** Check for newer versions at:
- https://github.com/quic/qidk (community versions)
- https://qpm.qualcomm.com/ (official versions)

Then build with that version:
```bash
# Docker or Podman
docker build --build-arg QNN_VERSION=YOUR_VERSION -t qnn-converter .
podman build --build-arg QNN_VERSION=YOUR_VERSION -t qnn-converter .
```

**Solution 3:** Use a local SDK file:

1. Download the SDK manually
2. Modify Dockerfile to use `COPY` instead of `wget`
3. Rebuild the image

### Issue: Out of memory during conversion

**Solution:** Increase container memory allocation:

**Docker Desktop:**
1. Docker Desktop → Settings → Resources
2. Increase Memory to at least 16GB for 7B models
3. Restart Docker

**Podman:**
Podman uses system memory directly (no artificial limits), but you can monitor usage:
```bash
# Monitor memory during conversion
watch -n 5 free -h
```

If you're hitting system limits, close other applications or use a smaller model.

### Issue: Conversion takes too long

**Solution:** Monitor progress with verbose logging:

**Docker:**
```bash
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25 \
  -e LOG_LEVEL=3 \
  qnn-converter
```

**Podman:**
```bash
podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=Qwen/Qwen2.5-7B-Instruct \
  -e OUTPUT_NAME=qwen25 \
  -e LOG_LEVEL=3 \
  qnn-converter
```

### Issue: Model requires authentication

**Error message:** 
```
Repository not found or requires authentication
```

**Solution:** Pass your Hugging Face token:

**Step 1: Create a token**
- Visit https://huggingface.co/settings/tokens
- Create a "Read" token
- Copy the token (starts with `hf_...`)

**Step 2: Request model access**
- Go to the model page (e.g., https://huggingface.co/meta-llama/Llama-3.1-8B-Instruct)
- Click "Request access" or "Agree and access repository"
- Wait for approval (can be instant or take time)

**Step 3: Use the token**

**Docker:**
```bash
# Export token (Linux/Mac)
export HF_TOKEN=hf_your_token_here

# Then run with token
docker run \
  -v $(pwd):/workspace \
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct \
  -e OUTPUT_NAME=llama-8b \
  -e HF_TOKEN=$HF_TOKEN \
  qnn-converter
```

**Podman:**
```bash
# Export token (Linux/Mac)
export HF_TOKEN=hf_your_token_here

# Then run with token
podman run \
  -v $(pwd):/workspace:z \
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct \
  -e OUTPUT_NAME=llama-8b \
  -e HF_TOKEN=$HF_TOKEN \
  qnn-converter
```

**Windows PowerShell:**
```powershell
# Set token
$env:HF_TOKEN="hf_your_token_here"

# Docker
docker run `
  -v ${PWD}:/workspace `
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct `
  -e OUTPUT_NAME=llama-8b `
  -e HF_TOKEN=$env:HF_TOKEN `
  qnn-converter

# Podman
podman run `
  -v ${PWD}:/workspace:z `
  -e MODEL_NAME=meta-llama/Meta-Llama-3.1-8B-Instruct `
  -e OUTPUT_NAME=llama-8b `
  -e HF_TOKEN=$env:HF_TOKEN `
  qnn-converter
```

**Security tip:** Don't share your token or commit it to git repositories!

---

## Advanced: QNN SDK Version Management

### Specifying SDK Version at Build Time

The Dockerfile accepts a `QNN_VERSION` build argument:

```bash
# Build with latest known version
docker build --build-arg QNN_VERSION=2.39.0.241219 -t qnn-converter:latest .

# Build with specific version for stability
docker build --build-arg QNN_VERSION=2.35.0.250530 -t qnn-converter:stable .
```

### Using Local SDK File

If you have the SDK downloaded locally:

1. Download SDK from: https://qpm.qualcomm.com/
2. Place it in the project directory
3. Modify the Dockerfile:

```dockerfile
# Replace the wget section with:
COPY qnn-sdk.zip /opt/qualcomm/
RUN cd /opt/qualcomm && \
    unzip -q qnn-sdk.zip && \
    rm qnn-sdk.zip
```

### Multi-Version Support

Build multiple versions for different use cases:

```bash
# Stable version
docker build --build-arg QNN_VERSION=2.35.0.250530 -t qnn-converter:stable .

# Latest version
docker build --build-arg QNN_VERSION=2.39.0.241219 -t qnn-converter:latest .

# Use stable for production
docker run -v $(pwd):/workspace qnn-converter:stable

# Use latest for testing
docker run -v $(pwd):/workspace qnn-converter:latest
```

---

## Performance Expectations

| Model Size | Conversion Time | Output Size | RAM Required |
|------------|----------------|-------------|--------------|
| 1B params  | 5-10 min       | ~1-2 GB     | 8 GB         |
| 7B params  | 30-60 min      | ~5-8 GB     | 16 GB        |
| 13B params | 60-120 min     | ~10-15 GB   | 24 GB        |
| 23B params | 2-4 hours      | ~20-25 GB   | 32 GB        |

---

## Next Steps

After conversion, the model folder is ready to use on your Windows Snapdragon device:

```bash
# If you ran Docker on the same machine, the model is already in your directory
# Just navigate to it:
cd qwen25-7b/model

# If you need to transfer it, compress first:
zip -r qwen25-7b.zip qwen25-7b/

# Or copy to a different location
cp -r qwen25-7b /mnt/c/Users/YourName/Documents/
```

Then follow the Foundry Local or ONNX Runtime GenAI documentation to run inference on your Qualcomm NPU!