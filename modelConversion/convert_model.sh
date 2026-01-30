#!/bin/bash
set -e

echo "=========================================="
echo "QNN Model Conversion Container"
echo "=========================================="
echo "Model: $MODEL_NAME"
echo "Output Directory: $OUTPUT_DIR"
echo "Output Name: $OUTPUT_NAME"
echo "Precision: $PRECISION"
echo "Device: $DEVICE"
echo "Provider: $PROVIDER"
echo "Cache Directory: $CACHE_DIR"
echo "Aggressive Memory Management: $AGGRESSIVE_CLEANUP"
echo "=========================================="

# Function to display memory usage
show_memory() {
    echo ""
    echo "=== Memory Status ==="
    free -h | grep -E "Mem:|Swap:"
    echo "===================="
    echo ""
}

# Function to cleanup and free memory
cleanup_memory() {
    echo "Cleaning up memory..."
    
    # Force garbage collection in Python processes
    pkill -SIGUSR1 python3 2>/dev/null || true
    
    # Sync filesystem
    sync
    
    # Drop caches (requires privileged mode or will silently fail)
    echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || echo "  (Cache clearing requires --privileged mode)"
    
    # Force Python garbage collection by running a quick Python script
    python3 -c "import gc; gc.collect()" 2>/dev/null || true
    
    # Small delay to let cleanup settle
    sleep 3
    
    show_memory
}

# Aggressive cleanup function
aggressive_cleanup() {
    if [ "$AGGRESSIVE_CLEANUP" = "true" ]; then
        echo ""
        echo "=== Aggressive Memory Cleanup ==="
        
        # Clear Python cache
        find /tmp -name "__pycache__" -type d -exec rm -rf {} + 2>/dev/null || true
        find ~/.cache -type f -delete 2>/dev/null || true
        
        # Remove Hugging Face hub cache (except our downloaded model)
        if [ -d ~/.cache/huggingface/hub ]; then
            echo "Clearing Hugging Face temporary cache..."
            find ~/.cache/huggingface/hub -type f -name "*.lock" -delete 2>/dev/null || true
            find ~/.cache/huggingface/hub -type d -name "tmp*" -exec rm -rf {} + 2>/dev/null || true
        fi
        
        # Compact memory
        sync
        echo 1 > /proc/sys/vm/compact_memory 2>/dev/null || true
        
        cleanup_memory
    else
        cleanup_memory
    fi
}

# Construct full output path
OUTPUT_PATH="$OUTPUT_DIR/$OUTPUT_NAME"

# Show initial memory
echo ""
echo "Initial memory state:"
show_memory

# Authenticate with Hugging Face if token is provided
if [ ! -z "$HF_TOKEN" ]; then
    echo "Authenticating with Hugging Face..."
    huggingface-cli login --token $HF_TOKEN
fi

# Stage 1: Download model to cache (if not already cached)
echo ""
echo "=========================================="
echo "STAGE 1: Downloading Model"
echo "=========================================="

CACHE_MODEL_PATH="$CACHE_DIR/$(echo $MODEL_NAME | tr '/' '_')"

if [ -d "$CACHE_MODEL_PATH" ]; then
    echo "✓ Model already cached at: $CACHE_MODEL_PATH"
    echo "Skipping download..."
else
    echo "Downloading $MODEL_NAME to cache..."
    mkdir -p "$CACHE_DIR"
    
    # Download with progress
    huggingface-cli download "$MODEL_NAME" \
        --local-dir "$CACHE_MODEL_PATH" \
        --local-dir-use-symlinks False
    
    echo "✓ Download complete!"
    
    # Aggressive cleanup after download
    echo ""
    echo "Stage 1 complete - cleaning up..."
    aggressive_cleanup
fi

# Stage 2: ONNX Conversion
echo ""
echo "=========================================="
echo "STAGE 2: ONNX Conversion & Quantization"
echo "=========================================="
echo "This may take 30-60 minutes for 7B models..."
echo "Watch for memory pressure - conversion is memory-intensive"
show_memory

# Build trust_remote_code flag
TRUST_FLAG=""
if [ "$TRUST_REMOTE_CODE" = "true" ]; then
    TRUST_FLAG="--trust_remote_code"
fi

# Build QNN-specific flags for LLM models
EXTRA_ARGS=""
if [ "$PROVIDER" = "QNNExecutionProvider" ]; then
    # Add required dynamic shape parameters for QNN
    # These specify batch size = 1 and sequence length = 2048
    EXTRA_ARGS="--dynamic-to-fixed-shape-dim-param batch sequence --dynamic-to-fixed-shape-dim-value 1 2048"
fi

# Set Python memory management environment variables
export PYTHONUNBUFFERED=1
export MALLOC_TRIM_THRESHOLD_=100000

# Run Olive conversion using cached model
olive auto-opt \
    --model_name_or_path "$CACHE_MODEL_PATH" \
    $TRUST_FLAG \
    --output_path "$OUTPUT_PATH" \
    --device "$DEVICE" \
    --provider "$PROVIDER" \
    --use_ort_genai \
    --precision "$PRECISION" \
    --log_level "$LOG_LEVEL" \
    $EXTRA_ARGS

echo ""
echo "Stage 2 complete - cleaning up..."
aggressive_cleanup

# Stage 3: Finalization
echo ""
echo "=========================================="
echo "STAGE 3: Finalization"
echo "=========================================="

echo "=========================================="
echo "Conversion complete!"
echo "Model saved to: $OUTPUT_PATH"
echo "=========================================="

# Create inference template if requested
if [ ! -z "$CREATE_INFERENCE_TEMPLATE" ] && [ "$CREATE_INFERENCE_TEMPLATE" = "true" ]; then
    echo "Creating inference template..."
    python3 - << EOF
import json
import os
from transformers import AutoTokenizer

model_path = "$OUTPUT_PATH/model"
model_name = "$MODEL_NAME"

try:
    tokenizer = AutoTokenizer.from_pretrained(model_name)
    
    chat = [
        {"role": "system", "content": "You are a helpful assistant."},
        {"role": "user", "content": "{Content}"},
    ]
    
    template = tokenizer.apply_chat_template(chat, tokenize=False, add_generation_prompt=True)
    
    json_template = {
        "Name": os.path.basename(model_path),
        "PromptTemplate": {
            "assistant": "{Content}",
            "prompt": template
        }
    }
    
    json_file = os.path.join(model_path, "inference_model.json")
    with open(json_file, "w") as f:
        json.dump(json_template, f, indent=2)
    
    print(f"Inference template created: {json_file}")
except Exception as e:
    print(f"Warning: Could not create inference template: {e}")
EOF
fi

# List output files
echo ""
echo "Output files:"
ls -lh "$OUTPUT_PATH/model/" 2>/dev/null || ls -lh "$OUTPUT_PATH/" || echo "No output files found"

echo ""
echo "To use this model on your Snapdragon device:"
echo "1. Copy the model directory to your Windows machine"
echo "2. Install onnxruntime-genai for ARM64 Windows"
echo "3. Run inference using the QNN execution provider"