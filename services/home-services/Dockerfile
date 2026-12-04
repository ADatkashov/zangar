FROM eclipse-temurin:21-jdk AS build
WORKDIR /service
COPY gradlew settings.gradle build.gradle ./
COPY gradle gradle
RUN ./gradlew --no-daemon --version
COPY src src
RUN ./gradlew --no-daemon bootJar -x test

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /service/build/libs/service.jar .
USER 10001:10001
# Tuned for a 512 MB / 0.1 CPU container (Render Free): serial GC, C1 only, small thread stacks. Measured by ops/ci-free-fit.sh.
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=60 -XX:+UseSerialGC -XX:TieredStopAtLevel=1 -Xss512k -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
