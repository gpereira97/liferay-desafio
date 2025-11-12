#!/bin/bash
set -e

# Configurações
VERSION="${1:-latest}"
REGISTRY="${DOCKER_USERNAME:-gabrielps97}"
IMAGE_NAME="cloud-infra"
NAMESPACE="cloud-infra"
DEPLOYMENT_NAME="life-app"

echo -e " Building Docker image..."
docker build -t "$REGISTRY/$IMAGE_NAME:$VERSION" -f Dockerfile .

echo -e " Pushing to registry..."
docker push "$REGISTRY/$IMAGE_NAME:$VERSION"

echo -e " Deploying to Kubernetes..."
kubectl set image deployment/$DEPLOYMENT_NAME $DEPLOYMENT_NAME="$REGISTRY/$IMAGE_NAME:$VERSION" -n $NAMESPACE

echo -e " Waiting for rollout to complete..."
kubectl rollout status deployment/$DEPLOYMENT_NAME -n $NAMESPACE --timeout=5m

kubectl get pods -n $NAMESPACE -l app=$DEPLOYMENT_NAME