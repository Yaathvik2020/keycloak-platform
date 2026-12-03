plugins {
    java
}

group = "com.example.keycloak"
version = "1.0.0"

val keycloakVersion = project.property("keycloakVersion") as String
val awsJdbcWrapperVersion = project.property("awsJdbcWrapperVersion") as String

java {
    toolchain { languageVersion.set(JavaLanguageVersion.of(21)) }
}

repositories { mavenCentral() }

// Third-party jars that must be dropped into /opt/keycloak/providers as-is
val providerJars = configurations.create("providerJars") { isTransitive = false }

dependencies {
    // Keycloak APIs are provided by the server at runtime -> compileOnly
    compileOnly("org.keycloak:keycloak-core:$keycloakVersion")
    compileOnly("org.keycloak:keycloak-server-spi:$keycloakVersion")
    compileOnly("org.keycloak:keycloak-server-spi-private:$keycloakVersion")
    compileOnly("org.jboss.logging:jboss-logging:3.6.3.Final")

    testImplementation(platform("org.junit:junit-bom:6.2.0-M1"))
    testImplementation("org.junit.jupiter:junit-jupiter")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")
    testImplementation("org.keycloak:keycloak-server-spi:$keycloakVersion")
    testImplementation("org.keycloak:keycloak-server-spi-private:$keycloakVersion")
    testImplementation("org.jboss.logging:jboss-logging:3.6.3.Final")

    // Aurora: fast failover + IAM-aware driver. Keycloak loads it from providers/.
    providerJars("software.amazon.jdbc:aws-advanced-jdbc-wrapper:$awsJdbcWrapperVersion")
}

tasks.test { useJUnitPlatform() }

// build/providers/ = our extension jar + third-party provider jars
tasks.register<Copy>("collectProviders") {
    dependsOn(tasks.jar)
    from(tasks.jar)
    from(providerJars)
    into(layout.buildDirectory.dir("providers"))
}
