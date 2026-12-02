# ZANGAR Identity: reproducible, optimized Keycloak image (never `start-dev`).
# Build context is platform/identity (see compose.yml and .github/workflows/identity-image.yml):
#   docker build -f keycloak/Dockerfile platform/identity
# Versions and digests are pinned; bump the Keycloak image, sms-otp/build.gradle `kc` and the compose/Terraform references together.
# keycloak 26.8.2 digest verified with `docker pull` on 2026-12-01; gradle 8.14.3-jdk21 digest likewise.
ARG KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.8.2@sha256:7e66a96e4739239070aeaf72e4c5decf0f7f682cfc725b9f7ea2b336eaba38b3
ARG SPI_STAGE=spi
ARG GRADLE_IMAGE=gradle:8.14.3-jdk21@sha256:21bd311ed01360c189b8870c6b6e988199ff10f72d445d02fb39d3cff9da91d7

# 1) Phone OTP authenticator SPI: unit tests must pass for the jar to be produced.
FROM ${GRADLE_IMAGE} AS spi
WORKDIR /src
COPY sms-otp/ ./
# Maven Central is occasionally unreachable from CI networks (429 observed on main 2026-12-02): bounded retries with growing pauses (up to ~7 min), then fail.
RUN for i in 1 2 3 4 5 6; do gradle --no-daemon --console=plain test jar && exit 0; echo "gradle attempt $i failed, retrying"; sleep $((i * 20)); done; exit 1

# 1b) Optional: a jar built outside Docker (only for sandboxes whose container network cannot reach Maven Central).
#     Select with --build-arg SPI_STAGE=spi-prebuilt. CI and release builds use the default `spi` stage.
FROM scratch AS spi-prebuilt
COPY sms-otp/build/libs/zangar-identity-phone-otp.jar /src/build/libs/

FROM ${SPI_STAGE} AS spi-out

# 2) Keycloak build stage: build-time options are baked in and cannot be changed with `start --optimized`.
FROM ${KEYCLOAK_IMAGE} AS builder
ENV KC_DB=postgres \
    KC_HEALTH_ENABLED=true \
    KC_METRICS_ENABLED=true \
    KC_HTTP_MANAGEMENT_HEALTH_ENABLED=false \
    KC_EVENT_METRICS_USER_ENABLED=true \
    KC_HTTP_RELATIVE_PATH=/
COPY --from=spi-out --chown=keycloak:keycloak /src/build/libs/zangar-identity-phone-otp.jar /opt/keycloak/providers/
COPY --chown=keycloak:keycloak keycloak/themes/zangar /opt/keycloak/themes/zangar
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
