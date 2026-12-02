#!/usr/bin/env bash
set -euo pipefail

# Deploy Alloy to maimons-infra EC2 instance
# This script uploads environment variables and installs Alloy via Grafana's installer

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"
INSTANCE_ID="${INSTANCE_ID:-i-0514c3cee4f0f8b26}"  # maimons-infra instance
AWS_REGION="eu-central-1"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "❌ Error: .env file not found at $ENV_FILE"
  exit 1
fi

echo "=========================================="
echo "Deploying Grafana Alloy to EC2 instance"
echo "=========================================="
echo "Instance: $INSTANCE_ID"
echo "Region: $AWS_REGION"
echo ""

# Read environment file and prepare export statements
ENV_EXPORTS=$(sed 's/^/export /' "$ENV_FILE" | tr '\n' '; ')

# Upload .env file to instance
echo "→ Uploading environment file to instance..."
aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --region "$AWS_REGION" \
  --document-name "AWS-RunShellScript" \
  --parameters "commands=[
    \"mkdir -p /etc/alloy\",
    \"cat > /etc/alloy/alloy.env << 'EOF'
$(cat "$ENV_FILE")
EOF\"
  ]" \
  --output text \
  --query 'Command.CommandId' \
  > /tmp/ssm_upload.txt

UPLOAD_COMMAND_ID=$(cat /tmp/ssm_upload.txt)
echo "✓ Upload command sent: $UPLOAD_COMMAND_ID"

# Wait for upload to complete
sleep 2

# Run Alloy installation script with environment variables
echo "→ Running Alloy installation script..."
aws ssm send-command \
  --instance-ids "$INSTANCE_ID" \
  --region "$AWS_REGION" \
  --document-name "AWS-RunShellScript" \
  --parameters "commands=[
    \"source /etc/alloy/alloy.env\",
    \"/bin/sh -c \\\"\$(curl -fsSL https://storage.googleapis.com/cloud-onboarding/alloy/scripts/install-linux.sh)\\\"\"
  ]" \
  --output text \
  --query 'Command.CommandId' \
  > /tmp/ssm_install.txt

INSTALL_COMMAND_ID=$(cat /tmp/ssm_install.txt)
echo "✓ Installation command sent: $INSTALL_COMMAND_ID"
echo ""
echo "Installation in progress. Monitor at:"
echo "  aws ssm get-command-invocation --command-id $INSTALL_COMMAND_ID --instance-id $INSTANCE_ID --region $AWS_REGION"
echo ""
echo "Verify deployment with:"
echo "  aws ssm send-command --instance-ids $INSTANCE_ID --region $AWS_REGION --document-name AWS-RunShellScript --parameters 'commands=[\"systemctl status alloy\"]'"
