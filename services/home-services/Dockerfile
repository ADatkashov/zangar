# Build context is the repository root: the service compiles platform/db-routing and platform/global-data (see Dockerfile.dockerignore).
FROM eclipse-temurin:21-jdk AS build
COPY platform/db-routing/settings.gradle platform/db-routing/build.gradle /build/platform/db-routing/
COPY platform/db-routing/src /build/platform/db-routing/src
COPY platform/global-data/settings.gradle platform/global-data/build.gradle /build/platform/global-data/
COPY platform/global-data/src /build/platform/global-data/src
WORKDIR /build/services/home-services
COPY services/home-services/gradlew services/home-services/settings.gradle services/home-services/build.gradle ./
COPY services/home-services/gradle gradle
RUN ./gradlew --no-daemon --version
COPY services/home-services/src src
RUN i=1; while :; do ./gradlew --no-daemon bootJar -x test >/tmp/gradle.log 2>&1 && { cat /tmp/gradle.log; exit 0; }; cat /tmp/gradle.log; if [ "$i" -ge 6 ] || grep -Eq '[0-9]+ tests? completed, [0-9]+ failed|[A-Za-z]+Test > .* FAILED|\.java:[0-9]+: error:|Compilation failed|Some tests failed' /tmp/gradle.log || ! grep -Eqi 'Could not (GET|HEAD|download)|status code[: ]+(429|5[0-9][0-9])|Too Many Requests|Read timed out|Connect timed out|Connection reset|Remote host terminated|Premature end of Content-Length|UnknownHostException|Temporary failure in name resolution|SSLHandshakeException|Tunnel failed' /tmp/gradle.log; then exit 1; fi; echo "dependency download failed, retry $i"; sleep $((i * 30)); i=$((i + 1)); done

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /build/services/home-services/build/libs/service.jar .
USER 10001:10001
# Tuned for a 512 MB / 0.1 CPU container (Render Free): serial GC, C1 only, small thread stacks. Measured by ops/ci-free-fit.sh.
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=60 -XX:+UseSerialGC -XX:TieredStopAtLevel=1 -Xss512k -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
