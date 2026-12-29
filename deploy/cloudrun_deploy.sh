#!/usr/bin/env bash
# ==============================================================================
# VERITAS Google Cloud Run Deployment Script
# ==============================================================================
set -euo pipefail

# Configuration
PROJECT_ID="${GCP_PROJECT_ID:-your-gcp-project-id}"
REGION="${GCP_REGION:-us-central1}"
SERVICE_NAME="veritas-backend"
REPO_NAME="veritas"
IMAGE_TAG="us-central1-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/backend:latest"

echo "=== Deploying VERITAS to Google Cloud Run ==="
echo "Project ID: ${PROJECT_ID}"
echo "Region:     ${REGION}"
echo "Service:    ${SERVICE_NAME}"
echo "Image Tag:  ${IMAGE_TAG}"

# Ensure artifact registry repo exists
gcloud artifacts repositories create "${REPO_NAME}" \
    --repository-format=docker \
    --location="${REGION}" \
    --description="VERITAS Container Images" 2>/dev/null || true

# Configure Docker Authentication
gcloud auth configure-docker "${REGION}-docker.pkg.dev" --quiet

# Build and Push Container Image
echo "Building Docker container image..."
docker build -t "${IMAGE_TAG}" -f backend/Dockerfile .

echo "Pushing image to Google Artifact Registry..."
docker push "${IMAGE_TAG}"

# Deploy to Cloud Run
echo "Deploying container image to Cloud Run..."
gcloud run deploy "${SERVICE_NAME}" \
    --image="${IMAGE_TAG}" \
    --region="${REGION}" \
    --platform=managed \
    --allow-unauthenticated \
    --min-instances=1 \
    --max-instances=10 \
    --memory=1Gi \
    --cpu=1 \
    --timeout=300 \
    --set-env-vars="ENV=production,PORT=8080" \
    --set-secrets="DATABASE_URL=DATABASE_URL:latest,SECRET_KEY=SECRET_KEY:latest,JWT_SECRET_KEY=JWT_SECRET_KEY:latest,ANTHROPIC_API_KEY=ANTHROPIC_API_KEY:latest"

echo "=== Deployment Successfully Completed ==="
gcloud run services describe "${SERVICE_NAME}" --region="${REGION}" --format="value(status.url)"
