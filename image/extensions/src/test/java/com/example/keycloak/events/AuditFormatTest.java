package com.example.keycloak.events;

import org.junit.jupiter.api.Test;

import java.util.LinkedHashMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** Pure unit tests: no Keycloak classes are loaded. */
class AuditFormatTest {

    @Test
    void escapesSpecialCharacters() {
        assertEquals("a\\\"b\\\\c\\n", AuditFormat.escape("a\"b\\c\n"));
    }

    @Test
    void skipsNullFields() {
        Map<String, String> m = new LinkedHashMap<>();
        m.put("a", "1");
        m.put("b", null);
        assertEquals("{\"a\":\"1\"}", AuditFormat.toJson(m));
    }

    @Test
    void redactsSensitiveDetails() {
        String json = AuditFormat.userEvent(0L, "LOGIN_ERROR", "rac", "web-portal", null, null,
                "10.0.0.1", "invalid_user_credentials",
                Map.of("username", "alice", "code", "secret-code"));

        assertTrue(json.contains("\"type\":\"LOGIN_ERROR\""));
        assertTrue(json.contains("\"detail.username\":\"alice\""));
        assertTrue(json.contains("\"detail.code\":\"***\""));
        assertFalse(json.contains("secret-code"));
        assertFalse(json.contains("userId"), "null fields must be omitted");
    }

    @Test
    void formatsAdminEvent() {
        String json = AuditFormat.adminEvent(0L, "UPDATE", "CLIENT", "clients/123", "rac",
                "admin-id", "security-admin-console", "10.0.0.2", null);

        assertTrue(json.startsWith("{\"kind\":\"admin\""));
        assertTrue(json.contains("\"resourcePath\":\"clients/123\""));
        assertFalse(json.contains("error"));
    }
}
