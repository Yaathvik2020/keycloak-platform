package com.example.keycloak.events;

import org.keycloak.Config;
import org.keycloak.events.EventListenerProvider;
import org.keycloak.events.EventListenerProviderFactory;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;

public class JsonAuditEventListenerProviderFactory implements EventListenerProviderFactory {

    public static final String ID = "json-audit";

    @Override
    public EventListenerProvider create(KeycloakSession session) {
        return new JsonAuditEventListenerProvider();
    }

    @Override
    public void init(Config.Scope config) { }

    @Override
    public void postInit(KeycloakSessionFactory factory) { }

    @Override
    public void close() { }

    @Override
    public String getId() {
        return ID;
    }
}
