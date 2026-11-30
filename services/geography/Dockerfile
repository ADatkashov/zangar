FROM eclipse-temurin:21-jdk AS build
WORKDIR /service
COPY build.sh .
COPY src/ src/
RUN sh build.sh

FROM eclipse-temurin:21-jre
WORKDIR /service
COPY --from=build /service/build/service.jar .
USER 10001:10001
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/service/service.jar"]
