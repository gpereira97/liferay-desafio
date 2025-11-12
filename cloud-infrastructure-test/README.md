# Cloud Infrastructure Project

Production-grade Kubernetes deployment for TypeORM Express application.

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
✅ CI/CD pipelines
✅ Infrastructure as Code
✅ Health checks & monitoring
✅ Security best practices

## Structure

```
.
├── src/                    # Application source
├── k8s/                    # Kubernetes manifests
├── helm/                   # Helm charts
├── scripts/                # Automation scripts
├── .github/workflows/      # CI/CD pipelines
└── terraform/              # Infrastructure code
```

## Deployment

### Local (k3d)
```bash
./scripts/setup-cluster.sh
```

### Production
```bash
./scripts/build-deploy.sh v1.0.0
```

## Development

```bash
# Install dependencies
yarn install

# Run locally
docker-compose up

# Build
yarn build

# Test
yarn test
```

## Documentation

- See DEPLOYMENT.md for detailed deployment guide
- See docs/ for additional documentation

## License

MIT
