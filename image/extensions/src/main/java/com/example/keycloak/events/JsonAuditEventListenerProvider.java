package com.example.keycloak.events;

import org.jboss.logging.Logger;
import org.keycloak.events.Event;
import org.keycloak.events.EventListenerProvider;
import org.keycloak.events.admin.AdminEvent;

/**
 * Writes one JSON line per user/admin event to the "audit" logger.
 * Pod logs are shipped to the SIEM, so this is our long-term audit trail
 * (the Keycloak DB only keeps events for a short expiry window).
 *
 * Enable per realm with events_listeners = ["jboss-logging", "json-audit"].
 */
public class JsonAuditEventListenerProvider implements EventListenerProvider {

    static final Logger AUDIT = Logger.getLogger("audit");

    @Override
    public void onEvent(Event event) {
        AUDIT.info(AuditJson.fromUserEvent(event));
    }

    @Override
    public void onEvent(AdminEvent event, boolean includeRepresentation) {
        // Never log the representation: it can contain secrets (client secrets, credentials)
        AUDIT.info(AuditJson.fromAdminEvent(event));
    }

    @Override
    public void close() {
        // nothing to release
    }
}
