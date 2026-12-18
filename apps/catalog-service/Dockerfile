# syntax=docker/dockerfile:1
FROM eclipse-temurin:21-jdk AS build
WORKDIR /workspace

COPY gradlew gradlew.bat build.gradle settings.gradle ./
COPY gradle ./gradle
COPY apps/catalog-service/build.gradle apps/catalog-service/build.gradle
COPY apps/identity-service/build.gradle apps/identity-service/build.gradle
COPY apps/config-service/build.gradle apps/config-service/build.gradle
COPY apps/inventory-service/build.gradle apps/inventory-service/build.gradle

RUN ./gradlew :apps:catalog-service:dependencies --no-daemon

COPY apps/catalog-service apps/catalog-service
RUN ./gradlew :apps:catalog-service:bootJar --no-daemon -x test

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --no-create-home --shell /usr/sbin/nologin omnisync
COPY --from=build /workspace/apps/catalog-service/build/libs/*.jar app.jar
USER omnisync

EXPOSE 8084
ENTRYPOINT ["java", "-XX:+UseContainerSupport", "-jar", "app.jar"]
