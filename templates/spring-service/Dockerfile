FROM gradle:8.14-jdk21 AS build
WORKDIR /service
COPY --chown=gradle:gradle . .
RUN gradle --no-daemon bootJar
FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /service/build/libs/service.jar .
USER 10001:10001
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
