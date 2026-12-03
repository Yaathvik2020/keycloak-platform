# syntax=docker/dockerfile:1.7
#
# Production Keycloak image
#   Stage 1 (extensions): compile our SPI extensions with Gradle and collect
#                         third-party provider jars (AWS Advanced JDBC Wrapper).
#   Stage 2 (builder):    add providers + build-time options, run `kc.sh build`
#                         so the runtime container starts with --optimized.
#   Stage 3 (runtime):    copy only the built server. No Gradle, no JDK tools.
#
# Bump KEYCLOAK_VERSION here AND in the git tag (v<KEYCLOAK_VERSION>-r<N>).
# CI fails the release if they don't match.

ARG KEYCLOAK_VERSION=26.8.2
ARG GRADLE_IMAGE=gradle:9.9.3-jdk21

############################
# Stage 1: extensions
############################
FROM ${GRADLE_IMAGE} AS extensions
ARG KEYCLOAK_VERSION
WORKDIR /workspace

# Copy build scripts first so dependency resolution is cached separately from sources
COPY extensions/settings.gradle.kts extensions/build.gradle.kts extensions/gradle.properties ./
RUN --mount=type=cache,target=/home/gradle/.gradle \
    gradle --no-daemon -PkeycloakVersion=${KEYCLOAK_VERSION} dependencies > /dev/null

COPY extensions/src ./src
RUN --mount=type=cache,target=/home/gradle/.gradle \
    gradle --no-daemon -PkeycloakVersion=${KEYCLOAK_VERSION} clean test collectProviders

############################
# Stage 2: builder
############################
FROM quay.io/keycloak/keycloak:${KEYCLOAK_VERSION} AS builder

# Build-time options (baked into the optimized server)
# db-driver is a BUILD-time option (ignored at runtime on an optimized image)
ENV KC_DB=postgres \
    KC_DB_DRIVER=software.amazon.jdbc.Driver \
    KC_HEALTH_ENABLED=true \
    KC_METRICS_ENABLED=true \
    KC_FEATURES=token-exchange,passkeys

COPY --from=extensions /workspace/build/providers/*.jar /opt/keycloak/providers/
# Custom login theme (shows password-policy errors clearly, MFA enrolment help)
COPY themes/ /opt/keycloak/themes/

RUN /opt/keycloak/bin/kc.sh build && /opt/keycloak/bin/kc.sh show-config

############################
# Stage 3: runtime
############################
FROM quay.io/keycloak/keycloak:${KEYCLOAK_VERSION}
ARG KEYCLOAK_VERSION
LABEL org.opencontainers.image.title="keycloak" \
      org.opencontainers.image.description="Keycloak ${KEYCLOAK_VERSION} with company extensions" \
      org.opencontainers.image.source="https://github.com/Yaathvik2020/keycloak-platform"

COPY --from=builder /opt/keycloak/ /opt/keycloak/

USER 1000
EXPOSE 8080 9000
ENTRYPOINT ["/opt/keycloak/bin/kc.sh"]
CMD ["start", "--optimized"]
