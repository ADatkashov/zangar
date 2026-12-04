# SPIKE ONLY: a throwaway test image = the production-style Identity image + the spike provider jar. Never pushed, never deployed.
# Build context: platform/identity/spikes/native-code (the jar is built beforehand by the workflow).
ARG BASE_IMAGE=zangar-identity-keycloak:local
FROM ${BASE_IMAGE} AS builder
ENV KC_DB=postgres KC_HEALTH_ENABLED=true KC_METRICS_ENABLED=true KC_HTTP_MANAGEMENT_HEALTH_ENABLED=false \
    KC_EVENT_METRICS_USER_ENABLED=true KC_HTTP_RELATIVE_PATH=/
COPY --chown=keycloak:keycloak build/libs/zangar-native-code-spike.jar /opt/keycloak/providers/
USER 1000
RUN /opt/keycloak/bin/kc.sh build

FROM ${BASE_IMAGE}
COPY --from=builder /opt/keycloak/ /opt/keycloak/
ENV ZANGAR_NATIVE_SPIKE=1
USER 1000
