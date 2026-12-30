# Build context is the repository root: the service compiles platform/db-routing and platform/global-data (see Dockerfile.dockerignore).
FROM eclipse-temurin:21-jdk AS build
COPY platform/db-routing/settings.gradle platform/db-routing/build.gradle /build/platform/db-routing/
COPY platform/db-routing/src /build/platform/db-routing/src
COPY platform/global-data/settings.gradle platform/global-data/build.gradle /build/platform/global-data/
COPY platform/global-data/src /build/platform/global-data/src
WORKDIR /build/services/beauty
COPY services/beauty/gradlew services/beauty/settings.gradle services/beauty/build.gradle ./
COPY services/beauty/gradle gradle
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && /bin/sh ./gradlew --no-daemon --version
COPY services/beauty/src src
RUN i=1; while :; do /bin/sh ./gradlew --no-daemon bootJar -x test >/tmp/gradle.log 2>&1 && { cat /tmp/gradle.log; exit 0; }; cat /tmp/gradle.log; if [ "$i" -ge 6 ] || grep -Eq '[0-9]+ tests? completed, [0-9]+ failed|[A-Za-z]+Test > .* FAILED|\.java:[0-9]+: error:|Compilation failed|Some tests failed' /tmp/gradle.log || ! grep -Eqi 'Could not (GET|HEAD|download)|status code[: ]+(429|5[0-9][0-9])|Too Many Requests|Read timed out|Connect timed out|Connection reset|Remote host terminated|Premature end of Content-Length|UnknownHostException|Temporary failure in name resolution|SSLHandshakeException|Tunnel failed' /tmp/gradle.log; then exit 1; fi; echo "dependency download failed, retry $i"; sleep $((i * 30)); i=$((i + 1)); done

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /build/services/beauty/build/libs/service.jar .
USER 10001:10001
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
