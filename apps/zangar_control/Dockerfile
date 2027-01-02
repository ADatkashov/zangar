FROM eclipse-temurin:21-jdk-jammy AS builder
RUN sed -i 's|http://|https://|g' /etc/apt/sources.list && apt-get update && apt-get install -y --no-install-recommends git curl unzip xz-utils zip libglu1-mesa ca-certificates && rm -rf /var/lib/apt/lists/*
ENV CI=true FLUTTER_SUPPRESS_ANALYTICS=true GRADLE_OPTS="-Dorg.gradle.daemon=false -Dorg.gradle.workers.max=2"
RUN git clone --depth 1 --branch 3.50.1 https://github.com/flutter/flutter.git /opt/flutter
ENV TAR_OPTIONS=--no-same-owner
ENV PATH="/opt/flutter/bin:$PATH"
RUN flutter config --no-analytics && flutter precache --web
WORKDIR /src
COPY services/home-services/gradle/wrapper/ services/home-services/gradle/wrapper/
COPY services/home-services/gradlew services/home-services/gradlew
COPY packages/zangar_app_lock/ packages/zangar_app_lock/
COPY packages/zangar_beauty_api/ packages/zangar_beauty_api/
COPY packages/zangar_design/ packages/zangar_design/
COPY packages/zangar_device/ packages/zangar_device/
COPY packages/zangar_identity/ packages/zangar_identity/
COPY packages/zangar_maps_launcher/ packages/zangar_maps_launcher/
COPY packages/zangar_phone_signin/ packages/zangar_phone_signin/
COPY packages/zangar_push/ packages/zangar_push/
COPY packages/zangar_observability/ packages/zangar_observability/
COPY packages/zangar_realtime/ packages/zangar_realtime/
COPY apps/zangar_control/ apps/zangar_control/
WORKDIR /src/apps/zangar_control
# Environment label shown by the app; override with --build-arg for a non-DEV image.
ARG ZANGAR_ENV=DEV
RUN flutter pub get --enforce-lockfile && flutter build web --release --no-pub --no-web-resources-cdn --dart-define=ZANGAR_ENV="$ZANGAR_ENV"
RUN sh ../../services/home-services/gradlew --no-daemon -p bff bootJar && test -s bff/build/libs/control-web-0.1.0.jar

FROM eclipse-temurin:21-jre-jammy
WORKDIR /app
COPY --from=builder /src/apps/zangar_control/bff/build/libs/control-web-0.1.0.jar /app/control.jar
COPY apps/zangar_control/render-start.sh /app/start.sh
USER 10001:10001
EXPOSE 10000
ENTRYPOINT ["/bin/sh", "/app/start.sh"]
