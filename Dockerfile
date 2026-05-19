# ─────────────────────────────────────────────────────────────────────────────
# Stage 1 – Build the Go binary
# ─────────────────────────────────────────────────────────────────────────────
FROM golang:1.22-alpine AS builder

WORKDIR /build

# Cache dependencies first (vendor folder is included in the repo)
COPY go.mod go.sum ./
COPY vendor/ ./vendor/

# Copy source and build a static binary
COPY cmd/   ./cmd/
COPY server/ ./server/

RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -mod=vendor -ldflags="-s -w" -o server ./cmd/server

# ─────────────────────────────────────────────────────────────────────────────
# Stage 2 – Minimal runtime image
# ─────────────────────────────────────────────────────────────────────────────
FROM alpine:3.19

# ca-certificates needed for outbound TLS (Telegram bot, etc.)
RUN apk add --no-cache ca-certificates tzdata && \
    addgroup -S filesmd && adduser -S filesmd -G filesmd

WORKDIR /app

# Copy binary + web assets
COPY --from=builder /build/server ./server
COPY web/ ./web/

# Writable directories for persistent data
RUN mkdir -p /app/storage /app/tokens && \
    chown -R filesmd:filesmd /app

USER filesmd

EXPOSE 8000

CMD ["./server"]
