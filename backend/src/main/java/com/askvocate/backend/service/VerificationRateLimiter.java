package com.askvocate.backend.service;

import com.askvocate.backend.exception.DocumentVerificationException;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;

/**
 * Admission control for expensive verification work.
 *
 * <p>Two limits apply:
 * <ul>
 *   <li>a global cap on concurrent verifications, so the Python workers and CPU
 *       are never oversubscribed;</li>
 *   <li>a per-account rolling-hour cap on document submissions, so one account
 *       cannot monopolise the server by retrying uploads.</li>
 * </ul>
 *
 * <p>The counters are in-process. A single backend instance is the current
 * deployment; when the backend is scaled horizontally these should move to a
 * shared store (for example a MongoDB counter or Redis).
 */
@Service
public class VerificationRateLimiter {

    private final boolean enabled;
    private final int perUserHourlyLimit;
    private final long acquireTimeoutMs;
    private final Semaphore slots;
    private final ConcurrentHashMap<String, Deque<Long>> windows = new ConcurrentHashMap<>();

    @Autowired
    public VerificationRateLimiter(
            @Value("${verification.rate-limit-enabled:true}") boolean enabled,
            @Value("${verification.max-concurrent:4}") int maxConcurrent,
            @Value("${verification.per-user-hourly-limit:20}") int perUserHourlyLimit,
            @Value("${verification.acquire-timeout-ms:10000}") long acquireTimeoutMs) {
        this.enabled = enabled;
        this.perUserHourlyLimit = Math.max(1, perUserHourlyLimit);
        this.acquireTimeoutMs = Math.max(0, acquireTimeoutMs);
        this.slots = new Semaphore(Math.max(1, maxConcurrent), true);
    }

    private VerificationRateLimiter() {
        this.enabled = false;
        this.perUserHourlyLimit = Integer.MAX_VALUE;
        this.acquireTimeoutMs = 0;
        this.slots = new Semaphore(Integer.MAX_VALUE, true);
    }

    /** Used when the bean is absent (unit tests that construct services directly). */
    public static VerificationRateLimiter unlimited() {
        return new VerificationRateLimiter();
    }

    public Permit acquire(String userId, String action) {
        if (!enabled || userId == null || userId.isBlank()) {
            return Permit.NONE;
        }
        long now = System.currentTimeMillis();
        Deque<Long> window = windows.computeIfAbsent(userId, key -> new ArrayDeque<>());
        synchronized (window) {
            while (!window.isEmpty() && now - window.peekFirst() > TimeUnit.HOURS.toMillis(1)) {
                window.pollFirst();
            }
            if (window.size() >= perUserHourlyLimit) {
                throw new DocumentVerificationException(
                        "Too many " + action + " attempts. Please try again later.");
            }
            window.addLast(now);
        }
        boolean acquired;
        try {
            acquired = slots.tryAcquire(acquireTimeoutMs, TimeUnit.MILLISECONDS);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            rollback(window, now);
            throw new DocumentVerificationException("Verification was interrupted. Please retry.");
        }
        if (!acquired) {
            rollback(window, now);
            throw new DocumentVerificationException(
                    "Verification is busy right now. Please try again in a moment.");
        }
        return Permit.ACTIVE;
    }

    public void release(Permit permit) {
        if (permit != null && permit.active && enabled) {
            slots.release();
        }
    }

    private void rollback(Deque<Long> window, long timestamp) {
        synchronized (window) {
            window.removeLastOccurrence(timestamp);
        }
    }

    public record Permit(boolean active) {
        static final Permit NONE = new Permit(false);
        static final Permit ACTIVE = new Permit(true);
    }
}
