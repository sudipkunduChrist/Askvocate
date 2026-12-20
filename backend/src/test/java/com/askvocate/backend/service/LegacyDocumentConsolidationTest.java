package com.askvocate.backend.service;

import org.bson.Document;
import org.bson.types.ObjectId;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.aggregation.Aggregation;
import org.springframework.data.mongodb.core.aggregation.AggregationResults;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * Exercises {@link LegacyDocumentConsolidation} against mocked Mongo calls.
 *
 * <p>The migration is a one-time, in-place rewrite of the {@code documents} collection.
 * These tests pin the field mapping, the archive behaviour for rows that cannot be
 * represented, and idempotency on a second startup.
 */
@ExtendWith(MockitoExtension.class)
class LegacyDocumentConsolidationTest {

    private static final String DOCUMENTS = LegacyDocumentConsolidation.DOCUMENTS;
    private static final String ARCHIVE = LegacyDocumentConsolidation.ARCHIVE;
    private static final long UPLOADED_AT = 1_700_000_000_000L;

    @Mock MongoTemplate mongo;
    @Mock S3StorageService storage;
    @Mock AggregationResults<Document> aggregationResults;
    @InjectMocks LegacyDocumentConsolidation migration;

    @Test
    void migratesLegacyCertificateToCurrentShape() {
        ObjectId id = new ObjectId();
        String fileUrl = "https://bucket.s3.ap-south-1.amazonaws.com/documents/COP/front.jpg";
        Document legacy = legacyRow(id, "u1", "COP", fileUrl)
                .append("storagePath", "documents/COP")
                .append("ocrProcessed", true)
                .append("tamperFlagged", false)
                .append("extractedData", new Document("enrollmentYear", 2021));

        stubScan(List.of(legacy));
        when(mongo.findOne(any(Query.class), eq(Document.class), eq(DOCUMENTS))).thenReturn(null);
        when(storage.extractPublicId(fileUrl)).thenReturn("documents/COP/front.jpg");

        migration.run(null);

        ArgumentCaptor<Update> update = ArgumentCaptor.forClass(Update.class);
        verify(mongo).updateFirst(any(Query.class), update.capture(), eq(DOCUMENTS));

        Document changes = update.getValue().getUpdateObject();
        Document set = changes.get("$set", Document.class);
        Document unset = changes.get("$unset", Document.class);

        assertEquals("CERTIFICATE_OF_PRACTICE", set.getString("documentType"));
        assertEquals("PENDING", set.getString("verificationStatus"));
        assertEquals("LEGACY_UPLOAD", set.getString("pendingReason"));
        assertEquals(Instant.ofEpochMilli(UPLOADED_AT), set.get("createdAt"));
        assertEquals(Instant.ofEpochMilli(UPLOADED_AT), set.get("updatedAt"));

        @SuppressWarnings("unchecked")
        List<Document> refs = (List<Document>) set.get("storageReferences");
        assertEquals(1, refs.size());
        assertEquals("documents/COP/front.jpg", refs.get(0).getString("publicId"));
        assertEquals(fileUrl, refs.get(0).getString("secureUrl"));
        assertEquals("front", refs.get(0).getString("label"));

        Document extracted = set.get("extractedData", Document.class);
        assertEquals("2021", extracted.getString("enrollmentYear"));

        assertTrue(unset.keySet().containsAll(List.of(
                "docType", "status", "fileUrl", "storagePath", "uploadedAt",
                "ocrProcessed", "tamperFlagged")),
                "legacy fields must be removed: " + unset.keySet());

        verify(mongo, never()).insert(any(Document.class), eq(ARCHIVE));
        verify(mongo, never()).remove(any(Query.class), eq(DOCUMENTS));
    }

    @Test
    void secondRunIsANoOp() {
        Document legacy = legacyRow(new ObjectId(), "u1", "AADHAAR", null);
        when(mongo.find(any(Query.class), eq(Document.class), eq(DOCUMENTS)))
                .thenReturn(List.of(legacy))
                .thenReturn(List.of());
        when(mongo.findOne(any(Query.class), eq(Document.class), eq(DOCUMENTS))).thenReturn(null);
        stubAggregation(List.of());

        migration.run(null);
        migration.run(null);

        // Only the first run rewrites the row; the second sees no legacy rows.
        verify(mongo, times(1)).updateFirst(any(Query.class), any(Update.class), eq(DOCUMENTS));
    }

    @Test
    void unmappedLegacyTypeIsArchivedInsteadOfRewritten() {
        Document legacy = legacyRow(new ObjectId(), "u2", "SELFIE", null);
        stubScan(List.of(legacy));

        migration.run(null);

        ArgumentCaptor<Document> archived = ArgumentCaptor.forClass(Document.class);
        verify(mongo).insert(archived.capture(), eq(ARCHIVE));
        assertEquals("UNMAPPED_LEGACY_ROW", archived.getValue().getString("archiveReason"));
        assertNotNull(archived.getValue().get("archivedAt"));
        verify(mongo).remove(any(Query.class), eq(DOCUMENTS));
        verify(mongo, never()).updateFirst(any(Query.class), any(Update.class), eq(DOCUMENTS));
    }

    @Test
    void legacyRowIsArchivedWhenCurrentRowExists() {
        Document legacy = legacyRow(new ObjectId(), "u3", "PAN",
                "https://bucket.s3.ap-south-1.amazonaws.com/documents/PAN/pan.jpg");
        Document current = new Document("_id", new ObjectId())
                .append("userId", "u3")
                .append("documentType", "PAN")
                .append("verificationStatus", "VERIFIED")
                .append("storageReferences", List.of(new Document("publicId", "documents/PAN/front.jpg")
                        .append("secureUrl", "https://bucket.s3.ap-south-1.amazonaws.com/documents/PAN/front.jpg")
                        .append("label", "front")));

        stubScan(List.of(legacy));
        when(mongo.findOne(any(Query.class), eq(Document.class), eq(DOCUMENTS))).thenReturn(current);

        migration.run(null);

        verify(mongo).insert(any(Document.class), eq(ARCHIVE));
        verify(mongo).remove(any(Query.class), eq(DOCUMENTS));
        // The verified row is authoritative and must not be rewritten.
        verify(mongo, never()).updateFirst(any(Query.class), any(Update.class), eq(DOCUMENTS));
    }

    @Test
    void duplicateCurrentRowsKeepTheVerifiedOne() {
        ObjectId verifiedId = new ObjectId();
        ObjectId pendingId = new ObjectId();
        Document verified = new Document("_id", verifiedId)
                .append("userId", "u4")
                .append("documentType", "PAN")
                .append("verificationStatus", "VERIFIED")
                .append("updatedAt", Instant.parse("2025-01-02T00:00:00Z"));
        Document pending = new Document("_id", pendingId)
                .append("userId", "u4")
                .append("documentType", "PAN")
                .append("verificationStatus", "PENDING")
                .append("updatedAt", Instant.parse("2025-01-01T00:00:00Z"));
        Document group = new Document("_id", new Document("userId", "u4").append("documentType", "PAN"))
                .append("count", 2);

        when(mongo.find(any(Query.class), eq(Document.class), eq(DOCUMENTS)))
                .thenReturn(List.of())                        // legacy scan
                .thenReturn(List.of(pending, verified));      // duplicate lookup
        stubAggregation(List.of(group));

        migration.run(null);

        ArgumentCaptor<Document> archived = ArgumentCaptor.forClass(Document.class);
        verify(mongo).insert(archived.capture(), eq(ARCHIVE));
        assertEquals("DUPLICATE_CURRENT_ROW", archived.getValue().getString("archiveReason"));
        assertEquals(pendingId, archived.getValue().get("_id"));
        verify(mongo).remove(any(Query.class), eq(DOCUMENTS));
        verify(mongo, never()).updateFirst(any(Query.class), any(Update.class), eq(DOCUMENTS));
    }

    /** Stubs the initial legacy-row scan and the (always-run) duplicate aggregation. */
    private void stubScan(List<Document> legacyRows) {
        when(mongo.find(any(Query.class), eq(Document.class), eq(DOCUMENTS))).thenReturn(legacyRows);
        stubAggregation(List.of());
    }

    private void stubAggregation(List<Document> groups) {
        when(mongo.aggregate(any(Aggregation.class), eq(DOCUMENTS), eq(Document.class)))
                .thenReturn(aggregationResults);
        when(aggregationResults.getMappedResults()).thenReturn(groups);
    }

    private static Document legacyRow(ObjectId id, String userId, String docType, String fileUrl) {
        Document row = new Document("_id", id)
                .append("userId", userId)
                .append("docType", docType)
                .append("status", "UPLOADED")
                .append("uploadedAt", UPLOADED_AT);
        if (fileUrl != null) row.append("fileUrl", fileUrl);
        return row;
    }
}
