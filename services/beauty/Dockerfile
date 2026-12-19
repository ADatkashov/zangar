FROM eclipse-temurin:25-jdk AS build
WORKDIR /service
COPY gradlew settings.gradle build.gradle ./
COPY gradle gradle
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew && /bin/sh ./gradlew --no-daemon --version
COPY src src
RUN /bin/sh ./gradlew --no-daemon bootJar -x test

FROM eclipse-temurin:25-jre
WORKDIR /service
COPY --from=build /service/build/libs/service.jar .
USER 10001:10001
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
