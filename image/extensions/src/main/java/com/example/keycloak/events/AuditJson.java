package com.example.keycloak.events;

import org.keycloak.events.Event;
import org.keycloak.events.admin.AdminEvent;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

/** Small dependency-free JSON formatter for audit events. */
final class AuditJson {

    /** Event details that must never reach the logs. */
    private static final Set<String> REDACTED_DETAILS = Set.of("password", "code", "token", "refresh_token");

    private AuditJson() { }

    static String fromUserEvent(Event e) {
        Map<String, String> f = new LinkedHashMap<>();
        f.put("kind", "user");
        f.put("time", Instant.ofEpochMilli(e.getTime()).toString());
        f.put("type", String.valueOf(e.getType()));
        f.put("realmId", e.getRealmId());
        f.put("clientId", e.getClientId());
        f.put("userId", e.getUserId());
        f.put("sessionId", e.getSessionId());
        f.put("ip", e.getIpAddress());
        f.put("error", e.getError());
        if (e.getDetails() != null) {
            e.getDetails().forEach((k, v) ->
                f.put("detail." + k, REDACTED_DETAILS.contains(k) ? "***" : v));
        }
        return toJson(f);
    }

    static String fromAdminEvent(AdminEvent e) {
        Map<String, String> f = new LinkedHashMap<>();
        f.put("kind", "admin");
        f.put("time", Instant.ofEpochMilli(e.getTime()).toString());
        f.put("operation", String.valueOf(e.getOperationType()));
        f.put("resourceType", String.valueOf(e.getResourceType()));
        f.put("resourcePath", e.getResourcePath());
        f.put("realmId", e.getRealmId());
        if (e.getAuthDetails() != null) {
            f.put("actorUserId", e.getAuthDetails().getUserId());
            f.put("actorClientId", e.getAuthDetails().getClientId());
            f.put("ip", e.getAuthDetails().getIpAddress());
        }
        f.put("error", e.getError());
        return toJson(f);
    }

    static String toJson(Map<String, String> fields) {
        StringBuilder sb = new StringBuilder("{");
        boolean first = true;
        for (Map.Entry<String, String> en : fields.entrySet()) {
            if (en.getValue() == null) continue;
            if (!first) sb.append(',');
            first = false;
            sb.append('"').append(escape(en.getKey())).append("\":\"").append(escape(en.getValue())).append('"');
        }
        return sb.append('}').toString();
    }

    static String escape(String s) {
        StringBuilder out = new StringBuilder(s.length() + 8);
        for (char c : s.toCharArray()) {
            switch (c) {
                case '"' -> out.append("\\\"");
                case '\\' -> out.append("\\\\");
                case '\n' -> out.append("\\n");
                case '\r' -> out.append("\\r");
                case '\t' -> out.append("\\t");
                default -> {
                    if (c < 0x20) out.append(String.format("\\u%04x", (int) c));
                    else out.append(c);
                }
            }
        }
        return out.toString();
    }
}
