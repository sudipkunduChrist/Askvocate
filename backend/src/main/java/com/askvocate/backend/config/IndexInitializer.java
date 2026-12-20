package com.askvocate.backend.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.data.domain.Sort;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.index.Index;
import org.springframework.data.mongodb.core.index.PartialIndexFilter;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.schema.JsonSchemaObject;
import org.springframework.stereotype.Component;

import java.time.Duration;

/**
 * Ensures the compound lookup indexes used by the document and selfie flows.
 * Index creation is best-effort so restrictive database roles cannot stop startup.
 *
 * <p>Runs after the data migrations (for example
 * {@link com.askvocate.backend.service.LegacyDocumentConsolidation}) so unique
 * indexes are not attempted while legacy or duplicate rows are still present.
 */
@Component
@Order(100)
public class IndexInitializer implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(IndexInitializer.class);

    private final MongoTemplate mongo;

    public IndexInitializer(MongoTemplate mongo) {
        this.mongo = mongo;
    }

    @Override
    public void run(ApplicationArguments args) {
        // One email per role collection (cross-role uniqueness is enforced by EmailAccountService).
        // Partial on strings so profiles without an email are skipped instead of colliding on null.
        ensureUnique("clients", "email_unique", emailIndex(), "email_unique");
        ensureUnique("lawyers_fresher", "email_unique", emailIndex(), "email_unique");
        ensureUnique("lawyers_experienced", "email_unique", emailIndex(), "email_unique");
        // Exactly one document per (user, type); keyed hashes are globally unique.
        ensureUnique("documents", "user_document_type_unique",
                new Index().on("userId", Sort.Direction.ASC).on("documentType", Sort.Direction.ASC).unique(),
                "user_document_type");
        ensureUnique("documents", "pan_number_hash_unique",
                new Index().on("panNumberHash", Sort.Direction.ASC).unique().sparse(),
                "pan_number_hash");
        ensureUnique("documents", "enrollment_number_hash_unique",
                new Index().on("enrollmentNumberHash", Sort.Direction.ASC).unique().sparse(),
                "enrollment_number_hash");
        // Document and selfie lookups.
        ensure("documents", "manual_review_queue",
                new Index().on("requiresManualReview", Sort.Direction.ASC)
                        .on("documentType", Sort.Direction.ASC)
                        .on("updatedAt", Sort.Direction.DESC));
        ensure("selfie_verifications", "selfie_challenge",
                new Index().on("userId", Sort.Direction.ASC).on("challengeId", Sort.Direction.ASC));
        ensure("selfie_verifications", "selfie_aadhaar",
                new Index().on("userId", Sort.Direction.ASC)
                        .on("aadhaarDocumentId", Sort.Direction.ASC)
                        .on("aadhaarSubmissionToken", Sort.Direction.ASC)
                        .on("verificationStatus", Sort.Direction.ASC));
        // Background verification jobs: retry de-duplication and automatic expiry.
        ensure("verification_jobs", "job_idempotency",
                new Index().on("userId", Sort.Direction.ASC)
                        .on("idempotencyKey", Sort.Direction.ASC)
                        .on("createdAt", Sort.Direction.DESC));
        ensure("verification_jobs", "job_expiry",
                new Index().on("expiresAt", Sort.Direction.ASC).expire(Duration.ofHours(3)));
    }

    private void ensure(String collection, String name, Index index) {
        try {
            mongo.indexOps(collection).ensureIndex(index.named(name));
        } catch (Exception error) {
            log.warn("Could not ensure index {} on {}: {}", name, collection,
                    error.getClass().getSimpleName());
        }
    }

    private Index emailIndex() {
        return new Index().on("email", Sort.Direction.ASC).unique()
                .partial(PartialIndexFilter.of(
                        Criteria.where("email").type(JsonSchemaObject.Type.STRING)));
    }

    /**
     * Ensures a unique index. If an older, non-unique index exists with the same key
     * pattern (created by an earlier release), it is dropped and the unique index is
     * retried once. Duplicate rows make this fail; the error tells the operator to
     * clean them before the index can be created.
     */
    private void ensureUnique(String collection, String name, Index index, String legacyName) {
        try {
            mongo.indexOps(collection).ensureIndex(index.named(name));
            return;
        } catch (Exception first) {
            String message = String.valueOf(first.getMessage()).toLowerCase(java.util.Locale.ROOT);
            boolean duplicateRows = message.contains("e11000")
                    || message.contains("duplicate key")
                    || first instanceof org.springframework.dao.DataIntegrityViolationException;
            if (duplicateRows) {
                log.error("Could not create unique index {} on {} because duplicate rows exist. "
                        + "The existing index was left in place; remove duplicates, then restart.",
                        name, collection);
                return;
            }
            // Only replace a legacy index when the failure is an index-options
            // conflict. Anything else (network, permissions) must not drop it.
            boolean indexConflict = message.contains("index")
                    && (message.contains("conflict")
                        || message.contains("already exists")
                        || message.contains("different"));
            if (!indexConflict) {
                log.error("Could not create unique index {} on {} ({}). "
                                + "The existing index was left in place.",
                        name, collection, first.getClass().getSimpleName());
                return;
            }
            // Rebuild from scratch: the conflict may be a legacy name or the same name
            // with older options (for example a non-partial email index).
            dropIfPresent(collection, legacyName);
            if (!name.equals(legacyName)) dropIfPresent(collection, name);
            try {
                mongo.indexOps(collection).ensureIndex(index.named(name));
            } catch (Exception second) {
                log.error("Could not create unique index {} on {} ({}). "
                                + "Remove duplicate rows, then restart.",
                        name, collection, second.getClass().getSimpleName());
            }
        }
    }

    private void dropIfPresent(String collection, String name) {
        if (name == null) return;
        try {
            mongo.indexOps(collection).dropIndex(name);
            log.info("Dropped index {} on {} for rebuild", name, collection);
        } catch (Exception ignore) {
            // Index may not exist.
        }
    }
}
