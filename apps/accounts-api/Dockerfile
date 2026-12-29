# syntax=docker/dockerfile:1
# Stage 1 has the JDK and Maven; none of it reaches production.
FROM maven:3-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
RUN mvn -B -q dependency:go-offline
COPY src src
# Tests run inside the build: an image cannot exist unless its tests passed.
RUN mvn -B verify

FROM eclipse-temurin:25-jre-alpine
RUN apk upgrade --no-cache
WORKDIR /app
COPY --from=build /src/target/app.jar app.jar
# Numeric UID so Kubernetes can prove runAsNonRoot; OpenShift replaces it with its own.
USER 10001
EXPOSE 8080
# JVM sizes its heap from the container limit instead of the node's memory.
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=70", "-jar", "app.jar"]
