# Build context is the repository root: the service compiles platform/db-routing (see Dockerfile.dockerignore).
FROM eclipse-temurin:21-jdk AS build
COPY platform/db-routing/settings.gradle platform/db-routing/build.gradle /build/platform/db-routing/
COPY platform/db-routing/src /build/platform/db-routing/src
WORKDIR /build/services/feature-flags
COPY services/feature-flags/gradlew services/feature-flags/settings.gradle services/feature-flags/build.gradle ./
COPY services/feature-flags/gradle gradle
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && /bin/sh ./gradlew --no-daemon --version
COPY services/feature-flags/src src
RUN i=1; while :; do /bin/sh ./gradlew --no-daemon bootJar -x test >/tmp/gradle.log 2>&1 && { cat /tmp/gradle.log; exit 0; }; cat /tmp/gradle.log; if [ "$i" -ge 6 ] || grep -Eq '[0-9]+ tests? completed, [0-9]+ failed|[A-Za-z]+Test > .* FAILED|\.java:[0-9]+: error:|Compilation failed|Some tests failed' /tmp/gradle.log || ! grep -Eqi 'Could not (GET|HEAD|download)|status code[: ]+(429|5[0-9][0-9])|Too Many Requests|Read timed out|Connect timed out|Connection reset|Remote host terminated|Premature end of Content-Length|UnknownHostException|Temporary failure in name resolution|SSLHandshakeException|Tunnel failed' /tmp/gradle.log; then exit 1; fi; echo "dependency download failed, retry $i"; sleep $((i * 30)); i=$((i + 1)); done

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /build/services/feature-flags/build/libs/service.jar .
USER 10001:10001
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
