package com.example.keycloak.events;

import org.keycloak.events.Event;
import org.keycloak.events.admin.AdminEvent;
import org.keycloak.events.admin.AuthDetails;

/** Maps Keycloak event objects to plain values; all formatting lives in AuditFormat. */
final class AuditJson {

    private AuditJson() { }

    static String fromUserEvent(Event e) {
        return AuditFormat.userEvent(
                e.getTime(), String.valueOf(e.getType()), e.getRealmId(), e.getClientId(), e.getUserId(),
                e.getSessionId(), e.getIpAddress(), e.getError(), e.getDetails());
    }

    static String fromAdminEvent(AdminEvent e) {
        AuthDetails a = e.getAuthDetails();
        return AuditFormat.adminEvent(
                e.getTime(), String.valueOf(e.getOperationType()), String.valueOf(e.getResourceType()),
                e.getResourcePath(), e.getRealmId(),
                a != null ? a.getUserId() : null, a != null ? a.getClientId() : null,
                a != null ? a.getIpAddress() : null, e.getError());
    }
}
