package com.askvocate.backend.service;

import com.askvocate.backend.model.DocumentType;
import org.bson.Document;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.aggregation.Aggregation;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.Optional;

/**
 * Consolidates the retired {@code UserDoc} rows in the {@code documents} collection
 * into the current {@code UserDocument} shape.
 *
 * <p>The legacy upload API stored {@code docType}, {@code status}, {@code fileUrl} and
 * {@code uploadedAt}; current verification code reads {@code documentType},
 * {@code verificationStatus}, {@code storageReferences} and {@code createdAt}. Both
 * models wrote to the same collection, so without this migration the unique
 * {@code (userId, documentType)} index cannot be created and legacy rows leak into
 * document listings.
 *
 * <p>Runs before {@link com.askvocate.backend.config.IndexInitializer}. Idempotent: a
 * row is only touched while it still carries {@code docType}. Rows that cannot be
 * mapped (for example the old {@code SELFIE} uploads) are moved to
 * {@code documents_legacy_archive} instead of being deleted.
 */
@Component
@Order(0)
public class LegacyDocumentConsolidation implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(LegacyDocumentConsolidation.class);

    static final String DOCUMENTS = "documents";
    static final String ARCHIVE = "documents_legacy_archive";

    private final MongoTemplate mongo;
    private final S3StorageService storage;

    public LegacyDocumentConsolidation(MongoTemplate mongo, S3StorageService storage) {
        this.mongo = mongo;
        this.storage = storage;
    }

    @Override
    public void run(ApplicationArguments args) {
        List<Document> legacyRows = mongo.find(
                Query.query(Criteria.where("docType").exists(true)), Document.class, DOCUMENTS);

        int migrated = 0;
        int archived = 0;
        int merged = 0;
        for (Document row : legacyRows) {
            switch (consolidate(row)) {
                case MIGRATED -> migrated++;
                case ARCHIVED -> archived++;
                case MERGED -> merged++;
            }
        }
        int duplicates = archiveDuplicateCurrentRows();

        if (migrated + archived + merged + duplicates > 0) {
            log.info("Document consolidation: migrated={}, archived={}, merged={}, duplicateRows={}",
                    migrated, archived, merged, duplicates);
        }
    }

    private Outcome consolidate(Document row) {
        String userId = row.getString("userId");
        DocumentType type = mapType(row.getString("docType"));
        if (userId == null || userId.isBlank() || type == null) {
            archive(row, "UNMAPPED_LEGACY_ROW");
            return Outcome.ARCHIVED;
        }

        // A current row is authoritative: it may carry verification data. Keep it and
        // archive the legacy duplicate after moving any usable storage reference.
        Optional<Document> current = findCurrent(userId, type);
        if (current.isPresent()) {
            mergeStorage(current.get(), row);
            archive(row, "DUPLICATE_OF_CURRENT");
            return Outcome.MERGED;
        }

        Instant stamp = toInstant(row.get("uploadedAt"));
        Update update = new Update()
                .set("documentType", type.name())
                .set("verificationStatus", "PENDING")
                .set("pendingReason", "LEGACY_UPLOAD")
                .set("createdAt", stamp)
                .set("updatedAt", stamp)
                .unset("docType")
                .unset("status")
                .unset("fileUrl")
                .unset("storagePath")
                .unset("uploadedAt")
                .unset("ocrProcessed")
                .unset("tamperFlagged");

        List<Document> refs = storageRefs(row);
        if (!refs.isEmpty()) update.set("storageReferences", refs);
        normalizeExtractedData(row, update);

        mongo.updateFirst(Query.query(Criteria.where("_id").is(row.get("_id"))), update, DOCUMENTS);
        return Outcome.MIGRATED;
    }

    private DocumentType mapType(String legacyType) {
        if (legacyType == null) return null;
        return switch (legacyType.trim().toUpperCase(Locale.ROOT)) {
            case "AADHAAR" -> DocumentType.AADHAAR;
            case "PAN" -> DocumentType.PAN;
            case "BAR_CERTIFICATE" -> DocumentType.BAR_CERTIFICATE;
            case "BAR_COUNCIL_ID" -> DocumentType.BAR_COUNCIL_ID;
            case "DEGREE_CERTIFICATE" -> DocumentType.DEGREE_CERTIFICATE;
            case "COP", "CERTIFICATE_OF_PRACTICE" -> DocumentType.CERTIFICATE_OF_PRACTICE;
            case "AIBE_CERTIFICATE" -> DocumentType.AIBE_CERTIFICATE;
            // SELFIE uploads and unknown values cannot be represented as DocumentType.
            default -> null;
        };
    }

    private Optional<Document> findCurrent(String userId, DocumentType type) {
        return Optional.ofNullable(mongo.findOne(
                Query.query(Criteria.where("userId").is(userId).and("documentType").is(type.name())),
                Document.class, DOCUMENTS));
    }

    private List<Document> storageRefs(Document row) {
        Object existing = row.get("storageReferences");
        if (existing instanceof List<?> list && !list.isEmpty()) return List.of();

        String fileUrl = row.getString("fileUrl");
        if (fileUrl == null || fileUrl.isBlank()) return List.of();

        String publicId = null;
        try {
            publicId = storage.extractPublicId(fileUrl);
        } catch (Exception ignored) {
            // Keep the URL; the object key is only needed for management operations.
        }
        return List.of(new Document("publicId", publicId)
                .append("secureUrl", fileUrl)
                .append("label", "front"));
    }

    private void mergeStorage(Document current, Document legacy) {
        Object existing = current.get("storageReferences");
        if (existing instanceof List<?> list && !list.isEmpty()) return;

        List<Document> refs = storageRefs(legacy);
        if (refs.isEmpty()) return;

        mongo.updateFirst(Query.query(Criteria.where("_id").is(current.get("_id"))),
                new Update().set("storageReferences", refs), DOCUMENTS);
    }

    private void normalizeExtractedData(Document row, Update update) {
        Object value = row.get("extractedData");
        if (value == null) return;
        if (!(value instanceof Document fields)) {
            // The current model expects a flat string map; drop anything else.
            update.unset("extractedData");
            return;
        }
        Document normalized = new Document();
        fields.forEach((key, fieldValue) -> {
            if (fieldValue != null) normalized.put(key, String.valueOf(fieldValue));
        });
        update.set("extractedData", normalized);
    }

    /**
     * The unique {@code (userId, documentType)} index fails while duplicates exist.
     * Keep the strongest row (verified first, then most recent) and archive the rest.
     */
    private int archiveDuplicateCurrentRows() {
        Aggregation aggregation = Aggregation.newAggregation(
                Aggregation.match(Criteria.where("documentType").exists(true)),
                Aggregation.group("userId", "documentType").count().as("count"),
                Aggregation.match(Criteria.where("count").gt(1)));
        List<Document> groups = mongo.aggregate(aggregation, DOCUMENTS, Document.class)
                .getMappedResults();

        int archived = 0;
        for (Document group : groups) {
            Document key = group.get("_id", Document.class);
            if (key == null) continue;
            String userId = key.getString("userId");
            String type = key.getString("documentType");

            Criteria criteria = userCriteria(userId).and("documentType").is(type);
            // Copy: MongoTemplate may hand back an immutable list, and we sort in place.
            List<Document> rows = new ArrayList<>(
                    mongo.find(Query.query(criteria), Document.class, DOCUMENTS));
            rows.sort(bestFirst());
            for (int i = 1; i < rows.size(); i++) {
                archive(rows.get(i), "DUPLICATE_CURRENT_ROW");
                archived++;
            }
        }
        return archived;
    }

    private Criteria userCriteria(String userId) {
        return userId == null
                ? Criteria.where("userId").is(null)
                : Criteria.where("userId").is(userId);
    }

    private Comparator<Document> bestFirst() {
        return Comparator
                .comparingInt(LegacyDocumentConsolidation::statusPriority)
                .thenComparing(LegacyDocumentConsolidation::latestTimestamp,
                        Comparator.reverseOrder())
                .thenComparing(row -> String.valueOf(row.get("_id")));
    }

    private static int statusPriority(Document row) {
        String status = row.getString("verificationStatus");
        if ("VERIFIED".equals(status)) return 0;
        if ("PENDING".equals(status)) return 1;
        if ("REJECTED".equals(status)) return 2;
        return 3;
    }

    private static Instant latestTimestamp(Document row) {
        for (String field : List.of("verifiedAt", "updatedAt", "createdAt")) {
            Instant value = toInstantOrNull(row.get(field));
            if (value != null) return value;
        }
        return Instant.EPOCH;
    }

    private void archive(Document row, String reason) {
        Object id = row.get("_id");
        if (!mongo.exists(Query.query(Criteria.where("_id").is(id)), ARCHIVE)) {
            Document archived = new Document(row);
            archived.put("archivedAt", Instant.now());
            archived.put("archiveReason", reason);
            try {
                mongo.insert(archived, ARCHIVE);
            } catch (DuplicateKeyException alreadyArchived) {
                // Archived by a previous run; the delete below still finishes the move.
            }
        }
        mongo.remove(Query.query(Criteria.where("_id").is(id)), DOCUMENTS);
    }

    private static Instant toInstant(Object value) {
        Instant parsed = toInstantOrNull(value);
        return parsed == null ? Instant.now() : parsed;
    }

    private static Instant toInstantOrNull(Object value) {
        if (value instanceof Date date) return date.toInstant();
        if (value instanceof Number number) return Instant.ofEpochMilli(number.longValue());
        if (value instanceof String text && !text.isBlank()) {
            try {
                return Instant.parse(text);
            } catch (DateTimeParseException ignored) {
                return null;
            }
        }
        return null;
    }

    private enum Outcome {
        MIGRATED,
        ARCHIVED,
        MERGED
    }
}
