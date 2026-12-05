# syntax=docker/dockerfile:1
# Build from the repository root (the UI is built into the edge so it is served same-origin):
#   docker build -f gateway/Dockerfile -t eka-edge .
# All base images are multi-arch (linux/amd64 and linux/arm64).
FROM node:24-alpine AS ui
WORKDIR /ui
COPY ui/package.json ui/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY ui/angular.json ui/tsconfig.json ui/tsconfig.app.json ./
COPY ui/public public
COPY ui/src src
# The default (production) configuration; sign-in settings arrive at run time from
# GET /api/v1/auth/config, so the same build works in every environment.
RUN npx ng build --configuration production

FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build
COPY gateway/pom.xml .
RUN mvn -B -q dependency:go-offline
COPY gateway/src src
# Angular's application builder writes the site to dist/<project>/browser.
COPY --from=ui /ui/dist/ui/browser src/main/resources/static
RUN mvn -B -q package -DskipTests

FROM eclipse-temurin:21-jre
RUN useradd --system --uid 10001 edge
WORKDIR /app
COPY --from=build /build/target/eka-edge-*.jar app.jar
USER edge
EXPOSE 8080 8081
ENTRYPOINT ["java", "-jar", "app.jar"]
