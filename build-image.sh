#!/usr/bin/env sh
# ─────────────────────────────────────────────────────────────────────────────
# build-image.sh – Run this ONCE on TrueNAS via SSH to build the Docker image.
#
# Usage:
#   ssh root@<TRUENAS_IP>
#   sh build-image.sh
#
# After this completes, deploy docker-compose.yml via the TrueNAS UI.
# ─────────────────────────────────────────────────────────────────────────────
set -e

REPO_URL="https://github.com/zakirullin/files.md"
BUILD_DIR="/tmp/filesmd-build"
IMAGE_TAG="filesmd:latest"

echo "==> Cloning files.md repository..."
rm -rf "$BUILD_DIR"
git clone --depth=1 "$REPO_URL" "$BUILD_DIR"

echo "==> Copying Dockerfile into source tree..."
# Copy the Dockerfile that lives next to this script (if run locally)
# or download it if you're running this script directly on TrueNAS.
if [ -f "$(dirname "$0")/Dockerfile" ]; then
  cp "$(dirname "$0")/Dockerfile" "$BUILD_DIR/Dockerfile"
else
  # Fallback: write the Dockerfile inline
  cat > "$BUILD_DIR/Dockerfile" << 'DOCKERFILE'
FROM golang:1.22-alpine AS builder
WORKDIR /build
COPY go.mod go.sum ./
COPY vendor/ ./vendor/
COPY cmd/   ./cmd/
COPY server/ ./server/
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -mod=vendor -ldflags="-s -w" -o server ./cmd/server

FROM alpine:3.19
RUN apk add --no-cache ca-certificates tzdata && \
    addgroup -S filesmd && adduser -S filesmd -G filesmd
WORKDIR /app
COPY --from=builder /build/server ./server
COPY web/ ./web/
RUN mkdir -p /app/storage /app/tokens && \
    chown -R filesmd:filesmd /app
USER filesmd
EXPOSE 8000
CMD ["./server"]
DOCKERFILE
fi

echo "==> Building Docker image ($IMAGE_TAG)..."
docker build -t "$IMAGE_TAG" "$BUILD_DIR"

echo "==> Cleaning up build directory..."
rm -rf "$BUILD_DIR"

echo ""
echo "✅  Image built successfully: $IMAGE_TAG"
echo ""
echo "Next step: In the TrueNAS UI, go to:"
echo "  Apps → Discover Apps → ⋮ (top-right) → Install via YAML"
echo "  Paste the contents of docker-compose.yml and click Save."
echo ""
echo "Don't forget to:"
echo "  1. Create the storage datasets on your pool first."
echo "  2. Replace all <PLACEHOLDERS> in docker-compose.yml."
