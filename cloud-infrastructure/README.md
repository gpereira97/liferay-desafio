# Cloud Infrastructure Project

Solving the Liferay challenge.

## Quick Start

```bash
# Setup local cluster
./scripts/setup-cluster.sh

# Access application
curl http://localhost/posts
```

## Features

✅ Docker containerization
✅ Kubernetes manifests
✅ High availability (3 AZs)
✅ Helm charts
✅ Health checks & monitoring
✅ Security best practices
✅ Test
## Structure

```
.
├── src/                    # Application source
├── k8s/                    # Kubernetes manifests
├── helm/                   # Helm charts
├── scripts/                # Automation scripts
```

# Deployment Guide

## Prerequisites

- Docker 20.10+
- kubectl 1.24+
- Helm 3.8+
- k3d

## Deployment

### Local (k3d)
```bash
# 1. Create cluster
./scripts/setup-cluster.sh

# 2. Verify
kubectl get pods -n app-production

# 3. Access
curl http://app.local/posts
or
curl http://localhost/posts

```

### Update image deploy
```bash
./scripts/build-deploy.sh v1.0.0
```

## Deploy docker

```bash
# Run locally
docker-compose up

# Access application
curl http://localhost:3000/posts

```

## Helm Deployment

```bash
# 1. Deploy with Helm
helm upgrade --install app ./helm/app-chart/ \
  --namespace app-production 

# 3. Verify
kubectl rollout status deployment/app -n app-production
```

## Troubleshooting

```bash
# Check pods
kubectl get pods -n app-production

# View logs
kubectl logs -f deployment/app -n app-production

# Describe resources
kubectl describe deployment app -n app-production
```