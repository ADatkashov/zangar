# Build context is the repository root: the service compiles platform/global-data (see Dockerfile.dockerignore).
FROM eclipse-temurin:21-jdk AS build
COPY platform/global-data/settings.gradle platform/global-data/build.gradle /build/platform/global-data/
WORKDIR /build/services/platform-core
COPY services/platform-core/gradlew services/platform-core/settings.gradle services/platform-core/build.gradle ./
COPY services/platform-core/gradle gradle
COPY scripts/ci/gradle_retry.sh scripts/ci/resolve-dependencies.gradle /build/ci/
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && sh /build/ci/gradle_retry.sh /bin/sh ./gradlew --no-daemon --version
# Dependencies before sources: this layer changes only with the build files, so editing code downloads nothing and a
# throttled Maven Central cannot fail the build once the layer is cached.
RUN sh /build/ci/gradle_retry.sh /bin/sh ./gradlew --no-daemon -I /build/ci/resolve-dependencies.gradle \
    resolveDependencies :global-data:resolveDependencies
COPY platform/global-data/src /build/platform/global-data/src
COPY services/platform-core/src src
RUN sh /build/ci/gradle_retry.sh /bin/sh ./gradlew --no-daemon bootJar -x test

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /build/services/platform-core/build/libs/service.jar .
USER 10001:10001
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
