# ZANGAR Identity: reproducible, optimized Keycloak image (never start-dev).
# Version and digest are pinned; bump both together after reading the release notes and security advisories.
# keycloak 26.8.2 digest (linux/amd64 index) verified with `docker pull` on 2026-12-01.
ARG KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.8.2@sha256:7e66a96e4739239070aeaf72e4c5decf0f7f682cfc725b9f7ea2b336eaba38b3

FROM ${KEYCLOAK_IMAGE} AS builder
# Build-time options are baked in; they cannot be changed at runtime with `start --optimized`.
ENV KC_DB=postgres \
    KC_HEALTH_ENABLED=true \
    KC_METRICS_ENABLED=true \
    KC_HTTP_RELATIVE_PATH=/
COPY --chown=keycloak:keycloak providers/ /opt/keycloak/providers/
RUN /opt/keycloak/bin/kc.sh build

FROM ${KEYCLOAK_IMAGE}
COPY --from=builder /opt/keycloak/ /opt/keycloak/
# Heap is a percentage of the container limit, leaving room for metaspace and native memory.
ENV JAVA_OPTS_KC_HEAP="-XX:MaxRAMPercentage=65 -XX:InitialRAMPercentage=40" \
    KC_LOG_CONSOLE_OUTPUT=json
USER 1000
EXPOSE 8080 9000
ENTRYPOINT ["/opt/keycloak/bin/kc.sh"]
CMD ["start", "--optimized"]
