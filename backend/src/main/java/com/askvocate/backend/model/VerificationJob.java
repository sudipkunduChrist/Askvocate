package com.askvocate.backend.model;

import lombok.Getter;
import lombok.Setter;
import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.CompoundIndex;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.Instant;

/**
 * A background document-verification submission.
 *
 * <p>Uploads are accepted immediately and processed by a bounded worker pool.
 * The mobile app polls {@code GET /api/my-documents/jobs/{id}} until the status
 * is {@code DONE} or {@code FAILED}. Records expire automatically after two
 * hours, so the collection stays small.
 */
@Getter
@Setter
@Document("verification_jobs")
@CompoundIndex(name = "job_user_created", def = "{'userId': 1, 'createdAt': -1}")
public class VerificationJob {

    public static final String QUEUED = "QUEUED";
    public static final String RUNNING = "RUNNING";
    public static final String DONE = "DONE";
    public static final String FAILED = "FAILED";

    @Id
    private String id;
    private String userId;
    private DocumentType documentType;
    private String status = QUEUED;
    /** Client key or the image digest; makes retries return the same job. */
    private String idempotencyKey;
    private String error;
    private Instant createdAt = Instant.now();
    private Instant updatedAt = Instant.now();
    private Instant expiresAt = Instant.now().plusSeconds(2 * 60 * 60);
}
