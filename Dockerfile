# syntax=docker/dockerfile:1
ARG SERVER_BASE=ghcr.io/immich-app/immich-server:v4.0.0
FROM ${SERVER_BASE}
LABEL org.opencontainers.image.title="Vegito Pictures (Immich Server)" \
      org.opencontainers.image.source="https://github.com/vegito-app/pictures" \
      org.opencontainers.image.licenses="AGPL-3.0-only AND MIT"
COPY --chmod=0755 container-install.sh container-storage-check.sh container-entrypoint.sh /opt/vegito/
COPY LICENSE /opt/vegito/LICENSE
RUN /opt/vegito/container-install.sh
# Keep the upstream working directory, health check, tini and start command.
ENTRYPOINT ["tini", "--", "/opt/vegito/container-entrypoint.sh"]
CMD ["start.sh"]
