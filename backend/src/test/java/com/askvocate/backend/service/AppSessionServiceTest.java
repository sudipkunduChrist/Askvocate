package com.askvocate.backend.service;

import com.mongodb.client.MongoCollection;
import com.mongodb.client.MongoDatabase;
import org.bson.Document;
import org.bson.conversions.Bson;
import org.junit.jupiter.api.Test;
import org.springframework.data.mongodb.core.MongoTemplate;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

class AppSessionServiceTest {
    @Test
    void revokeDeletesTheSessionForTheBearerToken() {
        MongoTemplate mongo = mock(MongoTemplate.class);
        MongoDatabase database = mock(MongoDatabase.class);
        @SuppressWarnings("unchecked") MongoCollection<Document> sessions = mock(MongoCollection.class);
        when(mongo.getDb()).thenReturn(database);
        when(database.getCollection("app_sessions")).thenReturn(sessions);

        new AppSessionService(mongo).revoke("Bearer app-token");

        verify(sessions).deleteOne(any(Bson.class));
    }

    @Test
    void revokeIgnoresMissingOrMalformedHeaders() {
        MongoTemplate mongo = mock(MongoTemplate.class);
        MongoDatabase database = mock(MongoDatabase.class);
        @SuppressWarnings("unchecked") MongoCollection<Document> sessions = mock(MongoCollection.class);
        when(mongo.getDb()).thenReturn(database);
        when(database.getCollection("app_sessions")).thenReturn(sessions);

        AppSessionService service = new AppSessionService(mongo);
        service.revoke(null);
        service.revoke("");
        service.revoke("Basic abc");
        service.revoke("Bearer   ");

        verify(sessions, never()).deleteOne(any(Bson.class));
        verifyNoInteractions(mongo);
    }
}
