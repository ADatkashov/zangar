# Build context is the repository root: the service compiles platform/db-routing (see Dockerfile.dockerignore).
FROM eclipse-temurin:21-jdk AS build
COPY platform/db-routing/settings.gradle platform/db-routing/build.gradle /build/platform/db-routing/
WORKDIR /build/services/feature-flags
COPY services/feature-flags/gradlew services/feature-flags/settings.gradle services/feature-flags/build.gradle ./
COPY services/feature-flags/gradle gradle
COPY scripts/ci/gradle_retry.sh scripts/ci/resolve-dependencies.gradle /build/ci/
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && sh /build/ci/gradle_retry.sh /bin/sh ./gradlew --no-daemon --version
# Dependencies before sources: this layer changes only with the build files, so editing code downloads nothing and a
# throttled Maven Central cannot fail the build once the layer is cached.
RUN sh /build/ci/gradle_retry.sh /bin/sh ./gradlew --no-daemon -I /build/ci/resolve-dependencies.gradle \
    resolveDependencies :db-routing:resolveDependencies
COPY platform/db-routing/src /build/platform/db-routing/src
COPY services/feature-flags/src src
RUN sh /build/ci/gradle_retry.sh /bin/sh ./gradlew --no-daemon bootJar -x test

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /build/services/feature-flags/build/libs/service.jar .
USER 10001:10001
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
