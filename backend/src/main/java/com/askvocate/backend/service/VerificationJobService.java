package com.askvocate.backend.service;

import com.askvocate.backend.exception.DocumentVerificationException;
import com.askvocate.backend.model.DocumentType;
import com.askvocate.backend.model.VerificationJob;
import com.askvocate.backend.repository.VerificationJobRepository;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HexFormat;
import java.util.Optional;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Accepts an upload immediately, stores the bytes in a temporary file, and runs
 * the existing synchronous verifier on a bounded background worker pool.
 *
 * <p>Uploads are deduplicated per account by an idempotency key (or the image
 * digest), so a client retry after a timeout returns the original job instead of
 * running OCR again.
 */
@Service
public class VerificationJobService {
    private static final Logger log = LoggerFactory.getLogger(VerificationJobService.class);
    private static final long JOB_TTL_HOURS = 2;

    private final DocumentVerificationService verifier;
    private final VerificationJobRepository jobs;
    private final ThreadPoolExecutor executor;

    public VerificationJobService(DocumentVerificationService verifier,
                                  VerificationJobRepository jobs,
                                  @Value("${verification.job-workers:4}") int workers,
                                  @Value("${verification.job-queue-capacity:100}") int queueCapacity) {
        this.verifier = verifier;
        this.jobs = jobs;
        int workerCount = Math.max(1, workers);
        AtomicInteger counter = new AtomicInteger();
        this.executor = new ThreadPoolExecutor(
                workerCount, workerCount, 60, TimeUnit.SECONDS,
                new ArrayBlockingQueue<>(Math.max(1, queueCapacity)),
                runnable -> {
                    Thread thread = new Thread(runnable, "verification-job-" + counter.incrementAndGet());
                    thread.setDaemon(true);
                    return thread;
                },
                new ThreadPoolExecutor.AbortPolicy());
    }

    public VerificationJob submit(String userId, DocumentType type,
                                  MultipartFile front, MultipartFile back,
                                  String idempotencyKey) {
        String key = keyFor(idempotencyKey, front, back);
        if (key != null) {
            Optional<VerificationJob> existing =
                    jobs.findFirstByUserIdAndIdempotencyKeyOrderByCreatedAtDesc(userId, key);
            if (existing.isPresent()) {
                VerificationJob previous = existing.get();
                boolean recent = previous.getCreatedAt() != null
                        && previous.getCreatedAt().isAfter(Instant.now().minus(10, ChronoUnit.MINUTES));
                // A failed job is retryable; an in-flight or recent success is returned as-is.
                if (!VerificationJob.FAILED.equals(previous.getStatus()) && recent) {
                    return previous;
                }
            }
        }

        Path frontFile = null;
        Path backFile = null;
        try {
            frontFile = toTempFile(front);
            if (back != null && !back.isEmpty()) backFile = toTempFile(back);

            VerificationJob job = new VerificationJob();
            job.setUserId(userId);
            job.setDocumentType(type);
            job.setIdempotencyKey(key);
            job.setStatus(VerificationJob.QUEUED);
            job.setCreatedAt(Instant.now());
            job.setUpdatedAt(Instant.now());
            job.setExpiresAt(Instant.now().plus(JOB_TTL_HOURS, ChronoUnit.HOURS));
            job = jobs.save(job);

            final Path queuedFront = frontFile;
            final Path queuedBack = backFile;
            final String frontName = front.getOriginalFilename();
            final String frontType = front.getContentType();
            final String backName = back == null ? null : back.getOriginalFilename();
            final String backType = back == null ? null : back.getContentType();
            final String jobId = job.getId();
            try {
                executor.execute(() -> process(jobId, userId, type, queuedFront, queuedBack,
                        frontName, frontType, backName, backType));
            } catch (RejectedExecutionException busy) {
                cleanup(queuedFront, queuedBack);
                job.setStatus(VerificationJob.FAILED);
                job.setError("Verification is busy right now. Please try again in a moment.");
                job.setUpdatedAt(Instant.now());
                jobs.save(job);
            }
            return job;
        } catch (IOException error) {
            cleanup(frontFile, backFile);
            throw new DocumentVerificationException(
                    "The upload could not be stored for processing. Please try again.", error);
        }
    }

    public Optional<VerificationJob> get(String userId, String jobId) {
        if (jobId == null || jobId.isBlank()) return Optional.empty();
        return jobs.findById(jobId).filter(job -> userId != null && userId.equals(job.getUserId()));
    }

    private void process(String jobId, String userId, DocumentType type,
                         Path front, Path back,
                         String frontName, String frontType, String backName, String backType) {
        try {
            jobs.findById(jobId).ifPresent(job -> {
                job.setStatus(VerificationJob.RUNNING);
                job.setUpdatedAt(Instant.now());
                jobs.save(job);
            });
            FileMultipartFile frontFile = new FileMultipartFile("front", frontName, frontType, front);
            FileMultipartFile backFile = back == null ? null
                    : new FileMultipartFile("back", backName, backType, back);
            verifier.verifyDocument(userId, type, frontFile, backFile);
            finish(jobId, VerificationJob.DONE, null);
        } catch (Exception error) {
            String message = error instanceof DocumentVerificationException
                    ? error.getMessage()
                    : "Document verification could not be completed. Please try again.";
            log.warn("Verification job {} failed: {}", jobId, error.getClass().getSimpleName());
            finish(jobId, VerificationJob.FAILED, message);
        } finally {
            cleanup(front, back);
        }
    }

    private void finish(String jobId, String status, String error) {
        jobs.findById(jobId).ifPresent(job -> {
            job.setStatus(status);
            job.setError(error);
            job.setUpdatedAt(Instant.now());
            jobs.save(job);
        });
    }

    /** Prefer the client key; otherwise use a digest so identical retries collapse. */
    private String keyFor(String suppliedKey, MultipartFile front, MultipartFile back) {
        if (suppliedKey != null && !suppliedKey.isBlank()) {
            String clean = suppliedKey.replaceAll("[^A-Za-z0-9._:-]", "");
            return clean.length() > 100 ? clean.substring(0, 100) : clean;
        }
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            updateDigest(digest, front);
            updateDigest(digest, back);
            return "sha256:" + HexFormat.of().formatHex(digest.digest());
        } catch (Exception error) {
            return null;
        }
    }

    private void updateDigest(MessageDigest digest, MultipartFile file) throws IOException {
        if (file == null || file.isEmpty()) return;
        try (InputStream input = file.getInputStream()) {
            byte[] buffer = new byte[64 * 1024];
            int read;
            while ((read = input.read(buffer)) >= 0) {
                digest.update(buffer, 0, read);
            }
        }
    }

    private Path toTempFile(MultipartFile file) throws IOException {
        Path path = Files.createTempFile("askvocate-verify-", ".img");
        file.transferTo(path);
        return path;
    }

    private void cleanup(Path... paths) {
        for (Path path : paths) {
            if (path == null) continue;
            try {
                Files.deleteIfExists(path);
            } catch (IOException error) {
                log.warn("Could not delete temporary verification file: {}", error.getClass().getSimpleName());
            }
        }
    }

    @PreDestroy
    void shutdown() {
        executor.shutdownNow();
    }

    /** A file-backed MultipartFile: queued jobs do not hold image bytes in memory. */
    private static final class FileMultipartFile implements MultipartFile {
        private final String name;
        private final String originalFilename;
        private final String contentType;
        private final Path path;

        private FileMultipartFile(String name, String originalFilename, String contentType, Path path) {
            this.name = name;
            this.originalFilename = originalFilename;
            this.contentType = contentType;
            this.path = path;
        }

        @Override public String getName() { return name; }
        @Override public String getOriginalFilename() { return originalFilename; }
        @Override public String getContentType() { return contentType; }
        @Override public boolean isEmpty() { return getSize() == 0; }

        @Override
        public long getSize() {
            try {
                return Files.size(path);
            } catch (IOException error) {
                return 0;
            }
        }

        @Override public byte[] getBytes() throws IOException { return Files.readAllBytes(path); }
        @Override public InputStream getInputStream() throws IOException { return Files.newInputStream(path); }
        @Override public void transferTo(File dest) throws IOException { Files.copy(path, dest.toPath()); }
    }
}
