# ZANGAR Identity: reproducible, optimized Keycloak image (never `start-dev`).
# Build context is platform/identity (see compose.yml and .github/workflows/identity-image.yml):
#   docker build -f keycloak/Dockerfile platform/identity
# Versions and digests are pinned; bump the Keycloak image, sms-otp/build.gradle `kc` and the compose/Terraform references together.
# keycloak 26.8.4 digest verified with `docker pull` on 2026-12-26; gradle 8.14.3-jdk21 digest likewise.
ARG KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:26.8.4@sha256:d6fa62cdbf02f731d58ecc23d26dc90d3696a7bd839d6452189ad19b454bb165
ARG SPI_STAGE=spi
ARG GRADLE_IMAGE=gradle:8.14.3-jdk21@sha256:21bd311ed01360c189b8870c6b6e988199ff10f72d445d02fb39d3cff9da91d7

# 1) Phone OTP authenticator SPI: unit tests must pass for the jar to be produced.
FROM ${GRADLE_IMAGE} AS spi
WORKDIR /src
COPY sms-otp/ ./
# Maven Central is occasionally unreachable from CI networks (429 observed on main 2026-12-02 and 2026-12-19): up to 6 attempts with growing pauses (about 7 min), and ONLY when the log shows a dependency-download failure; a compile or test failure fails the build at once (tests/test_dockerfile_gradle_retry.py).
RUN i=1; while :; do gradle --no-daemon --console=plain test jar >/tmp/gradle.log 2>&1 && { cat /tmp/gradle.log; exit 0; }; cat /tmp/gradle.log; if [ "$i" -ge 6 ] || grep -Eq '[0-9]+ tests? completed, [0-9]+ failed|[A-Za-z]+Test > .* FAILED|\.java:[0-9]+: error:|Compilation failed|Some tests failed' /tmp/gradle.log || ! grep -Eqi 'Could not (GET|HEAD|download)|status code[: ]+(429|5[0-9][0-9])|Too Many Requests|Read timed out|Connect timed out|Connection reset|Remote host terminated|Premature end of Content-Length|UnknownHostException|Temporary failure in name resolution|SSLHandshakeException|Tunnel failed' /tmp/gradle.log; then exit 1; fi; echo "dependency download failed, retry $i"; sleep $((i * 30)); i=$((i + 1)); done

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
