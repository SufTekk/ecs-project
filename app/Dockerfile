# ---- Stage 1: build the IT-Tools frontend ----
FROM node:22-alpine AS frontend
ENV CI=true COREPACK_ENABLE_DOWNLOAD_PROMPT=0
RUN apk add --no-cache git
WORKDIR /src
RUN git clone --depth 1 --branch v2024.10.22-7ca5933 https://github.com/CorentinTh/it-tools.git .
RUN corepack enable && pnpm install --frozen-lockfile
RUN pnpm build

# ---- Stage 2: build the Go server with the frontend embedded ----
FROM golang:1.27 AS builder
WORKDIR /app
COPY . .
COPY --from=frontend /src/dist ./static
RUN CGO_ENABLED=0 go build -o server .

# ---- Stage 3: final ----
FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=builder /app/server /server
USER nonroot:nonroot
EXPOSE 8080
CMD ["/server"]

