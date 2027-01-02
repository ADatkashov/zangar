# Ephemeral self-hosted GitHub Actions runner for TRUSTED jobs only (read docs/ci-cd/RUNNER_ARCHITECTURE.md first).
# Nothing here is provisioned or registered by this repository.
#   docker build -f infrastructure/runners/Dockerfile --target linux   -t zangar-runner:linux   infrastructure/runners
#   docker build -f infrastructure/runners/Dockerfile --target android -t zangar-runner:android infrastructure/runners
# Bump RUNNER_VERSION together with both checksums (`sha256sum` of the release tarballs).
FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS linux
ARG TARGETARCH=amd64
ARG RUNNER_VERSION=2.339.1
ARG RUNNER_SHA256_X64=54f810059f43463d2caf9d57fec2fc04fab8f57fd207c6d77be57ff7f07ba11f
ARG RUNNER_SHA256_ARM64=e281e58381a03c67a5f4387b0323ac57c879e24872a46e14570b1ef0690f49d0
ENV DEBIAN_FRONTEND=noninteractive
RUN set -eu; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl git jq unzip xz-utils zip procps python3 python3-venv; \
    case "$TARGETARCH" in amd64) arch=x64; sha="$RUNNER_SHA256_X64" ;; arm64) arch=arm64; sha="$RUNNER_SHA256_ARM64" ;; *) exit 1 ;; esac; \
    curl -fsSL --retry 3 -o /tmp/runner.tgz "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-${arch}-${RUNNER_VERSION}.tar.gz"; \
    echo "${sha}  /tmp/runner.tgz" | sha256sum -c -; \
    mkdir -p /opt/actions-runner; tar -xzf /tmp/runner.tgz -C /opt/actions-runner; rm /tmp/runner.tgz; \
    /opt/actions-runner/bin/installdependencies.sh; \
    rm -rf /var/lib/apt/lists/*; \
    useradd --create-home --uid 1001 --shell /bin/bash runner; \
    install -d -o runner -g runner /runner
COPY --chmod=0755 entrypoint.sh job-started.sh healthcheck.sh /usr/local/bin/
# The hook runs before the first step of every job and fails untrusted ones.
ENV ACTIONS_RUNNER_HOOK_JOB_STARTED=/usr/local/bin/job-started.sh \
    HOME=/runner/home \
    RUNNER_TOOL_CACHE=/runner/_tool
USER runner
WORKDIR /runner
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 CMD ["/usr/local/bin/healthcheck.sh"]
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

FROM linux AS android
ARG CMDLINE_TOOLS=17093898
ARG CMDLINE_TOOLS_SHA256=c71a5ad028f8cd0ed744b0876beb0007f93d082a7ba3e215685bb2b6420da9d3
USER root
ENV ANDROID_HOME=/opt/android-sdk ANDROID_SDK_ROOT=/opt/android-sdk
RUN set -eu; \
    apt-get update; \
    apt-get install -y --no-install-recommends openjdk-21-jdk-headless libgl1 libpulse0; \
    curl -fsSL --retry 3 -o /tmp/clt.zip "https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS}_latest.zip"; \
    echo "${CMDLINE_TOOLS_SHA256}  /tmp/clt.zip" | sha256sum -c -; \
    mkdir -p "$ANDROID_HOME/cmdline-tools"; unzip -q /tmp/clt.zip -d "$ANDROID_HOME/cmdline-tools"; \
    mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"; rm /tmp/clt.zip; \
    chown -R runner:runner "$ANDROID_HOME"; \
    rm -rf /var/lib/apt/lists/*
USER runner
