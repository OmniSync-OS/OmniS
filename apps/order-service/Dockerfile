# syntax=docker/dockerfile:1
FROM eclipse-temurin:21-jdk AS build
WORKDIR /workspace

COPY gradlew gradlew.bat build.gradle settings.gradle ./
COPY gradle ./gradle
COPY apps/identity-service/build.gradle apps/identity-service/build.gradle
COPY apps/catalog-service/build.gradle apps/catalog-service/build.gradle
COPY apps/config-service/build.gradle apps/config-service/build.gradle
COPY apps/inventory-service/build.gradle apps/inventory-service/build.gradle
COPY apps/order-service/build.gradle apps/order-service/build.gradle

RUN ./gradlew :apps:order-service:dependencies --no-daemon

COPY apps/order-service apps/order-service
RUN ./gradlew :apps:order-service:bootJar --no-daemon -x test

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --no-create-home --shell /usr/sbin/nologin omnisync
ADD --checksum=sha256:90a6f1a7978a1b1b096dca6c57511ca48d3b8cf052f8e704baf358f34ea2f21b https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem /app/certs/rds-global-bundle.pem
RUN chmod 0444 /app/certs/rds-global-bundle.pem
COPY --from=build /workspace/apps/order-service/build/libs/*.jar app.jar
USER omnisync

EXPOSE 8087
ENTRYPOINT ["java", "-XX:+UseContainerSupport", "-jar", "app.jar"]
