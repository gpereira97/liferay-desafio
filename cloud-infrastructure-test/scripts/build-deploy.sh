#!/bin/bash
set -e

VERSION="${1:-latest}"
REGISTRY="${DOCKER_USERNAME:-gabrielps97}"

echo "Building Docker image..."
docker build -t "$REGISTRY/cloud-infra:$VERSION" -f Dockerfile .

echo "Pushing to registry..."
docker push "$REGISTRY/cloud-infra:$VERSION"

echo "Deploying to Kubernetes..."
kubectl set image deployment/app app="$REGISTRY/cloud-infra:$VERSION" -n app-production

echo "Deployment complete!"
