# Test-only S3 substitute, pinned to the upstream release used locally.
FROM golang:1.24.8-bookworm AS build
RUN git clone --depth 1 --branch RELEASE.2025-10-15T17-29-55Z \
      https://github.com/minio/minio.git /build/minio && \
    test "$(git -C /build/minio rev-parse HEAD)" = 9e49d5e7a648f00e26f2246f4dc28e6b07f8c84a
WORKDIR /build/minio
RUN CGO_ENABLED=0 GOMAXPROCS=2 go build -p 2 -trimpath -o /out/minio .
FROM debian:bookworm-slim
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY --from=build /out/minio /usr/local/bin/minio
ENTRYPOINT ["minio"]
CMD ["server", "/data"]
