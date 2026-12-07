# syntax=docker/dockerfile:1
# Spenticals backend image. Build context = backend/ :  docker build -t spenticals-backend backend
# Multi-stage: Maven build (tests are run in CI, not here) -> slim JRE runtime as a non-root user.

FROM maven:3.9.9-eclipse-temurin-21 AS build
WORKDIR /build
# Dependencies first so the layer is cached until pom.xml changes.
COPY pom.xml .
RUN --mount=type=cache,target=/root/.m2 mvn -B -q dependency:go-offline
COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B -q -DskipTests package \
    && cp target/spenticals-backend-*.jar app.jar

FROM eclipse-temurin:21-jre-alpine AS runtime
RUN addgroup -S -g 10001 app && adduser -S -u 10001 -G app -h /app app
WORKDIR /app
COPY --from=build --chown=app:app /build/app.jar app.jar
USER app:app
# Required at runtime (no defaults here, see docs/ops/RELEASE_CHECKLIST.md): DB_URL, DB_USERNAME, DB_PASSWORD,
# JWT_SECRET, CORS_ALLOWED_ORIGINS. Redis: REDIS_HOST / REDIS_PORT / REDIS_PASSWORD.
ENV SPRING_PROFILES_ACTIVE=prod \
    SERVER_PORT=8080 \
    JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD wget -qO- "http://127.0.0.1:${SERVER_PORT}/actuator/health/readiness" >/dev/null || exit 1
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
