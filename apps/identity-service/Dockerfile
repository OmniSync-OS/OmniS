# syntax=docker/dockerfile:1
FROM eclipse-temurin:21-jdk AS build
WORKDIR /workspace

COPY gradlew gradlew.bat build.gradle settings.gradle ./
COPY gradle ./gradle
COPY apps/identity-service/build.gradle apps/identity-service/build.gradle
COPY apps/catalog-service/build.gradle apps/catalog-service/build.gradle

RUN ./gradlew :apps:identity-service:dependencies --no-daemon

COPY apps/identity-service apps/identity-service
RUN ./gradlew :apps:identity-service:bootJar --no-daemon -x test

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --no-create-home --shell /usr/sbin/nologin omnisync
COPY --from=build /workspace/apps/identity-service/build/libs/*.jar app.jar
USER omnisync

EXPOSE 8083
ENTRYPOINT ["java", "-XX:+UseContainerSupport", "-jar", "app.jar"]
