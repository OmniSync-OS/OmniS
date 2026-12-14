# syntax=docker/dockerfile:1
FROM eclipse-temurin:21-jdk AS build
WORKDIR /workspace

COPY gradlew gradlew.bat build.gradle settings.gradle ./
COPY gradle ./gradle
COPY apps/identity-service/build.gradle apps/identity-service/build.gradle
COPY apps/catalog-service/build.gradle apps/catalog-service/build.gradle
COPY apps/config-service/build.gradle apps/config-service/build.gradle
COPY apps/inventory-service/build.gradle apps/inventory-service/build.gradle

RUN ./gradlew :apps:config-service:dependencies --no-daemon

COPY apps/config-service apps/config-service
RUN ./gradlew :apps:config-service:bootJar --no-daemon -x test

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --no-create-home --shell /usr/sbin/nologin omnisync
COPY --from=build /workspace/apps/config-service/build/libs/*.jar app.jar
USER omnisync

EXPOSE 8085
ENTRYPOINT ["java", "-XX:+UseContainerSupport", "-jar", "app.jar"]
