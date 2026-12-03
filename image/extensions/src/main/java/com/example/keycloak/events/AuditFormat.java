package com.example.keycloak.events;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

/**
 * Pure JSON formatting + redaction for audit events.
 * Deliberately has NO Keycloak imports, so it can be unit-tested without the
 * Keycloak server classpath (Keycloak's SPI jars don't declare all runtime deps).
 */
final class AuditFormat {

    /** Event details that must never reach the logs. */
    static final Set<String> REDACTED_DETAILS = Set.of("password", "code", "token", "refresh_token");

    private AuditFormat() { }

    static String userEvent(long timeMillis, String type, String realmId, String clientId, String userId,
                            String sessionId, String ip, String error, Map<String, String> details) {
        Map<String, String> f = new LinkedHashMap<>();
        f.put("kind", "user");
        f.put("time", Instant.ofEpochMilli(timeMillis).toString());
        f.put("type", type);
        f.put("realmId", realmId);
        f.put("clientId", clientId);
        f.put("userId", userId);
        f.put("sessionId", sessionId);
        f.put("ip", ip);
        f.put("error", error);
        if (details != null) {
            details.forEach((k, v) -> f.put("detail." + k, REDACTED_DETAILS.contains(k) ? "***" : v));
        }
        return toJson(f);
    }

    static String adminEvent(long timeMillis, String operation, String resourceType, String resourcePath,
                             String realmId, String actorUserId, String actorClientId, String ip, String error) {
        Map<String, String> f = new LinkedHashMap<>();
        f.put("kind", "admin");
        f.put("time", Instant.ofEpochMilli(timeMillis).toString());
        f.put("operation", operation);
        f.put("resourceType", resourceType);
        f.put("resourcePath", resourcePath);
        f.put("realmId", realmId);
        f.put("actorUserId", actorUserId);
        f.put("actorClientId", actorClientId);
        f.put("ip", ip);
        f.put("error", error);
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
