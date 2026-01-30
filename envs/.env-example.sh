# .env
# Environment variables for model conversion
# Copy this to .env and fill in your values

# ============================================================================
# Cloud Provider Credentials
# ============================================================================

# Hetzner - https://console.hetzner.com/projects/13046491/security/tokens
HETZNER_TOKEN=your_hetzner_api_token_here

# Scaleway - https://www.scaleway.com/en/docs/iam/how-to/create-api-keys/
SCALEWAY_ACCESS_KEY=your_scaleway_access_key_here
SCALEWAY_SECRET_KEY=your_scaleway_secret_key_here
SCALEWAY_ORG=your_scaleway_org_id_here

# ============================================================================
# Hugging Face - https://huggingface.co/settings/tokens
# ============================================================================
HF_TOKEN=your_huggingface_token_here

# ============================================================================
# Model Configuration
# ============================================================================
MODEL_NAME=Qwen/Qwen2.5-7B-Instruct
OUTPUT_NAME=qwen25-7b
PRECISION=int4

# ============================================================================
# Conversion Options
# ============================================================================
AGGRESSIVE_CLEANUP=true
AUTO_CLEANUP=true