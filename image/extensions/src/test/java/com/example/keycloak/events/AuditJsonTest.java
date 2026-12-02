package com.example.keycloak.events;

import org.junit.jupiter.api.Test;
import org.keycloak.events.Event;
import org.keycloak.events.EventType;

import java.util.LinkedHashMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

class AuditJsonTest {

    @Test
    void escapesSpecialCharacters() {
        assertEquals("a\\\"b\\\\c\\n", AuditJson.escape("a\"b\\c\n"));
    }

    @Test
    void skipsNullFields() {
        Map<String, String> m = new LinkedHashMap<>();
        m.put("a", "1");
        m.put("b", null);
        assertEquals("{\"a\":\"1\"}", AuditJson.toJson(m));
    }

    @Test
    void redactsSensitiveDetails() {
        Event e = new Event();
        e.setTime(0L);
        e.setType(EventType.LOGIN_ERROR);
        e.setRealmId("rac");
        e.setError("invalid_user_credentials");
        e.setDetails(Map.of("username", "alice", "code", "secret-code"));

        String json = AuditJson.fromUserEvent(e);

        assertTrue(json.contains("\"type\":\"LOGIN_ERROR\""));
        assertTrue(json.contains("\"detail.username\":\"alice\""));
        assertTrue(json.contains("\"detail.code\":\"***\""));
        assertFalse(json.contains("secret-code"));
    }
}
