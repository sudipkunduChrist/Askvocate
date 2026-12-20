package com.askvocate.backend.service;

import com.askvocate.backend.exception.DocumentVerificationException;
import io.micrometer.core.instrument.Metrics;
import io.micrometer.core.instrument.Timer;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Runs backend-owned document verification locally through a pool of persistent
 * Python workers.
 *
 * <p>Each worker loads OpenCV, Tesseract bindings and the UIDAI certificates once,
 * then serves newline-delimited JSON requests over stdin/stdout. This replaces the
 * old one-process-per-operation approach, which paid the interpreter and library
 * startup cost on every OCR/QR/selfie call.
 */
@Service
public class VisionVerificationClient {
    private static final Logger log = LoggerFactory.getLogger(VisionVerificationClient.class);
    private static final String EOF = "\u0000EOF";
    private static final long BORROW_TIMEOUT_SECONDS = 30;

    private final ObjectMapper mapper = new ObjectMapper();
    private final String pythonExecutable;
    private final String configuredWorkerPath;

    /** 0 = auto. Setter injection keeps direct test construction working. */
    private int poolSize = Math.max(2, Math.min(4, Runtime.getRuntime().availableProcessors()));
    private long timeoutSeconds = 120;

    private final Object poolLock = new Object();
    private volatile Semaphore slots;
    private final BlockingQueue<Worker> idle = new LinkedBlockingQueue<>();
    private final Set<Worker> workers = ConcurrentHashMap.newKeySet();
    private final AtomicBoolean closed = new AtomicBoolean(false);

    public VisionVerificationClient(
            @Value("${verification.python-executable:python}") String pythonExecutable,
            @Value("${verification.worker-path:}") String configuredWorkerPath) {
        this.pythonExecutable = pythonExecutable;
        this.configuredWorkerPath = configuredWorkerPath;
    }

    @Value("${verification.pool-size:0}")
    public void setPoolSize(int value) {
        if (value > 0) this.poolSize = value;
    }

    @Value("${verification.worker-timeout-seconds:120}")
    public void setWorkerTimeoutSeconds(long value) {
        if (value > 0) this.timeoutSeconds = value;
    }

    public QrResult verifyAadhaarQr(byte[] image, Map<String, String> printed, String maskedNumber) {
        try {
            Map<String, Object> request = new LinkedHashMap<>();
            request.put("operation", "aadhaarQr");
            request.put("imageBase64", Base64.getEncoder().encodeToString(image));
            request.put("printedData", printed);
            request.put("maskedDocumentNumber", maskedNumber);
            QrResult result = mapper.readValue(invoke(request, "aadhaarQr"), QrResult.class);
            return result != null ? result : QrResult.unavailable("QR verifier returned no result.");
        } catch (Exception error) {
            log.warn("Backend Aadhaar QR verification unavailable: {}: {}",
                    error.getClass().getSimpleName(), error.getMessage());
            return QrResult.unavailable("Aadhaar QR verification failed: " + safeErrorMessage(error));
        }
    }

    private String safeErrorMessage(Exception error) {
        String message = error.getMessage();
        if (message == null || message.isBlank()) return "check backend verification dependencies.";
        message = message.replaceAll("[\\r\\n]+", " ").trim();
        return message.length() > 240 ? message.substring(0, 240) : message;
    }

    public PanQrResult verifyPanQr(byte[] image) {
        try {
            Map<String, Object> request = new LinkedHashMap<>();
            request.put("operation", "panQr");
            request.put("imageBase64", Base64.getEncoder().encodeToString(image));
            PanQrResult result = mapper.readValue(invoke(request, "panQr"), PanQrResult.class);
            return result != null ? result : PanQrResult.unavailable("PAN QR verifier returned no result.");
        } catch (Exception error) {
            log.warn("Backend PAN QR verification unavailable: {}: {}",
                    error.getClass().getSimpleName(), error.getMessage());
            return PanQrResult.unavailable("PAN QR verification failed: " + safeErrorMessage(error));
        }
    }

    public PanQrResult verifyPanQrText(String qrText) {
        try {
            Map<String, Object> request = new LinkedHashMap<>();
            request.put("operation", "panQrText");
            request.put("qrText", qrText);
            PanQrResult result = mapper.readValue(invoke(request, "panQrText"), PanQrResult.class);
            return result != null ? result : PanQrResult.unavailable("PAN QR verifier returned no result.");
        } catch (Exception error) {
            log.warn("Backend PAN QR text verification unavailable: {}: {}",
                    error.getClass().getSimpleName(), error.getMessage());
            return PanQrResult.unavailable("PAN QR verification failed: " + safeErrorMessage(error));
        }
    }

    public BarCodeResult readBarCode(byte[] image) {
        try {
            Map<String, Object> request = Map.of("operation", "barCode",
                    "imageBase64", Base64.getEncoder().encodeToString(image));
            BarCodeResult result = mapper.readValue(invoke(request, "barCode"), BarCodeResult.class);
            return result != null ? result : BarCodeResult.unavailable("Barcode decoder returned no result.");
        } catch (Exception error) {
            log.warn("Backend barcode decoding unavailable: {}: {}",
                    error.getClass().getSimpleName(), error.getMessage());
            return BarCodeResult.unavailable("Barcode decoding failed: " + safeErrorMessage(error));
        }
    }

    public Map<String, Object> localOcr(byte[] image) {
        return localOcr(image, "");
    }

    public Map<String, Object> localOcr(byte[] image, String side) {
        try {
            Map<String, Object> request = Map.of("operation", "ocr", "side", side,
                    "imageBase64", Base64.getEncoder().encodeToString(image));
            Map<?, ?> result = mapper.readValue(invoke(request, "ocr"), Map.class);
            if (result == null) {
                throw new DocumentVerificationException("Backend OCR worker returned no response.");
            }
            Object reason = result.get("reason");
            if (reason instanceof String message && !message.isBlank()) {
                throw new DocumentVerificationException(message);
            }
            @SuppressWarnings("unchecked")
            Map<String, Object> ocr = (Map<String, Object>) result;
            return Map.copyOf(ocr);
        } catch (DocumentVerificationException error) {
            throw error;
        } catch (Exception error) {
            log.warn("Backend OCR worker failed: {}", error.getClass().getSimpleName());
            throw new DocumentVerificationException(
                    "Backend OCR is unavailable. Check Python, Tesseract, and verification dependencies.", error);
        }
    }

    public SelfieResult verifySelfie(byte[] qrImage, List<byte[]> frames, String expectedTurn) {
        return verifySelfieOperation("selfie", "qrImageBase64", qrImage, frames, expectedTurn);
    }

    /**
     * Matches selfies against the photo extracted (and stored) when the Aadhaar QR
     * was verified. Avoids re-downloading the card and re-verifying the QR on every
     * attempt.
     */
    public SelfieResult verifySelfieWithPhoto(byte[] referencePhoto, List<byte[]> frames, String expectedTurn) {
        return verifySelfieOperation("selfiePhoto", "photoBase64", referencePhoto, frames, expectedTurn);
    }

    private SelfieResult verifySelfieOperation(String operation, String imageField, byte[] image,
                                               List<byte[]> frames, String expectedTurn) {
        try {
            Map<String, Object> request = new LinkedHashMap<>();
            request.put("operation", operation);
            request.put(imageField, Base64.getEncoder().encodeToString(image));
            request.put("framesBase64", frames.stream().map(Base64.getEncoder()::encodeToString).toList());
            request.put("expectedTurn", expectedTurn);
            SelfieResult result = mapper.readValue(invoke(request, operation), SelfieResult.class);
            return result != null ? result : SelfieResult.unavailable("Selfie verifier returned no result.");
        } catch (Exception error) {
            log.warn("Backend selfie verification unavailable: {}", error.getClass().getSimpleName());
            return SelfieResult.unavailable("Selfie verifier is unavailable; check backend verification dependencies.");
        }
    }

    // ── Worker pool ─────────────────────────────────────────────────────

    private String invoke(Map<String, Object> request, String operation) {
        if (closed.get()) {
            throw new DocumentVerificationException("Backend verification is shutting down.");
        }
        Path worker = resolveWorker();
        byte[] payload;
        try {
            payload = mapper.writeValueAsBytes(request);
        } catch (Exception error) {
            throw new DocumentVerificationException("Could not prepare backend verification request.", error);
        }
        Semaphore pool = slots();
        boolean acquired;
        try {
            acquired = pool.tryAcquire(BORROW_TIMEOUT_SECONDS, TimeUnit.SECONDS);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            throw new DocumentVerificationException("Backend verification was interrupted.", error);
        }
        if (!acquired) {
            throw new DocumentVerificationException(
                    "Verification is busy right now. Please try again in a moment.");
        }
        Timer.Sample sample = Timer.start(Metrics.globalRegistry);
        Worker active = null;
        try {
            active = borrow(worker);
            String response = active.call(payload, timeoutSeconds);
            Map<?, ?> envelope = mapper.readValue(response, Map.class);
            if (envelope != null && envelope.get("error") instanceof String error) {
                throw new DocumentVerificationException(error + " " + active.stderrTail());
            }
            return response;
        } finally {
            if (active != null) giveBack(active);
            pool.release();
            sample.stop(Timer.builder("verification.worker.duration")
                    .tag("operation", operation)
                    .register(Metrics.globalRegistry));
        }
    }

    private Worker borrow(Path worker) {
        Worker existing;
        while ((existing = idle.poll()) != null) {
            if (existing.healthy()) return existing;
            discard(existing);
        }
        return start(worker);
    }

    private void giveBack(Worker worker) {
        if (worker.healthy() && !closed.get()) {
            idle.offer(worker);
        } else {
            discard(worker);
        }
    }

    private void discard(Worker worker) {
        workers.remove(worker);
        worker.close();
    }

    private Worker start(Path workerPath) {
        List<String> failures = new ArrayList<>();
        for (List<String> interpreter : pythonCommands()) {
            try {
                Worker worker = spawn(workerPath, interpreter);
                workers.add(worker);
                log.info("Started backend verification worker with {}", interpreter.get(0));
                return worker;
            } catch (Exception error) {
                failures.add(interpreter.get(0) + ": " + safeErrorMessage(error));
                log.warn("Backend verification worker failed with {}: {}", interpreter.get(0), safeErrorMessage(error));
            }
        }
        throw new DocumentVerificationException(
                "Backend verification worker could not run. Check the backend log for its Python startup error. "
                        + String.join("; ", failures));
    }

    private Worker spawn(Path workerPath, List<String> interpreter) throws IOException {
        List<String> command = new ArrayList<>(interpreter);
        command.add("-u");
        command.add(workerPath.toString());
        command.add("--serve");
        ProcessBuilder builder = new ProcessBuilder(command).directory(workerPath.getParent().toFile());
        builder.environment().put("PYTHONIOENCODING", "utf-8");
        Process process = builder.start();
        Worker worker = new Worker(process);
        try {
            worker.startReaders();
            String pong = worker.call(mapper.writeValueAsBytes(Map.of("operation", "ping")), 20);
            if (pong == null || !pong.contains("\"pong\"")) {
                throw new IOException("worker did not answer the startup ping");
            }
            return worker;
        } catch (Exception error) {
            worker.close();
            throw error instanceof IOException io ? io : new IOException(error.getMessage(), error);
        }
    }

    @PreDestroy
    void shutdown() {
        closed.set(true);
        Worker worker;
        while ((worker = idle.poll()) != null) {
            worker.close();
        }
        for (Worker active : new ArrayList<>(workers)) {
            active.close();
        }
        workers.clear();
    }

    private Semaphore slots() {
        Semaphore current = slots;
        if (current == null) {
            synchronized (poolLock) {
                if (slots == null) slots = new Semaphore(Math.max(1, poolSize), true);
                current = slots;
            }
        }
        return current;
    }

    /**
     * A long-lived Python process speaking one compact JSON object per line.
     * All mutable state is confined to the reader threads or guarded internally.
     */
    private final class Worker {
        private final Process process;
        private final BufferedWriter stdin;
        private final BlockingQueue<String> responses = new LinkedBlockingQueue<>();
        private final BlockingQueue<String> stderr = new LinkedBlockingQueue<>();
        private final AtomicBoolean healthy = new AtomicBoolean(true);
        private final AtomicBoolean readersStarted = new AtomicBoolean(false);

        private Worker(Process process) {
            this.process = process;
            this.stdin = new BufferedWriter(new OutputStreamWriter(process.getOutputStream(), StandardCharsets.UTF_8));
        }

        private void startReaders() {
            if (!readersStarted.compareAndSet(false, true)) return;
            Thread out = new Thread(() -> {
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        responses.offer(line);
                    }
                } catch (IOException ignored) {
                    // Process ended; the EOF marker below unblocks callers.
                } finally {
                    healthy.set(false);
                    responses.offer(EOF);
                }
            }, "verification-worker-stdout");
            out.setDaemon(true);
            out.start();

            Thread err = new Thread(() -> {
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(process.getErrorStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        stderr.offer(line);
                        if (stderr.size() > 50) stderr.poll();
                    }
                } catch (IOException ignored) {
                    // Process ended.
                }
            }, "verification-worker-stderr");
            err.setDaemon(true);
            err.start();
        }

        private String call(byte[] payload, long timeoutSeconds) {
            if (!process.isAlive()) {
                healthy.set(false);
                throw new DocumentVerificationException("Backend verification worker exited. " + stderrTail());
            }
            try {
                stdin.write(new String(payload, StandardCharsets.UTF_8));
                stdin.write('\n');
                stdin.flush();
            } catch (IOException error) {
                healthy.set(false);
                throw new DocumentVerificationException("Backend verification worker is unavailable. " + stderrTail(), error);
            }
            String line;
            try {
                line = responses.poll(timeoutSeconds, TimeUnit.SECONDS);
            } catch (InterruptedException error) {
                Thread.currentThread().interrupt();
                healthy.set(false);
                throw new DocumentVerificationException("Backend verification was interrupted.", error);
            }
            if (line == null) {
                healthy.set(false);
                throw new DocumentVerificationException("Backend verification timed out. Please retry.");
            }
            if (EOF.equals(line)) {
                healthy.set(false);
                throw new DocumentVerificationException("Backend verification worker exited. " + stderrTail());
            }
            return line;
        }

        private boolean healthy() {
            return healthy.get() && process.isAlive();
        }

        private String stderrTail() {
            if (stderr.isEmpty()) return "";
            List<String> lines = new ArrayList<>(stderr);
            String last = lines.get(lines.size() - 1);
            return last.length() > 240 ? last.substring(0, 240) : last;
        }

        private void close() {
            healthy.set(false);
            try {
                stdin.close();
            } catch (IOException ignored) {
                // Already closed.
            }
            process.destroy();
            try {
                if (!process.waitFor(2, TimeUnit.SECONDS)) process.destroyForcibly();
            } catch (InterruptedException error) {
                Thread.currentThread().interrupt();
                process.destroyForcibly();
            }
        }
    }

    // ── Interpreter and worker discovery ────────────────────────────────

    private List<List<String>> pythonCommands() {
        if (pythonExecutable != null && !pythonExecutable.isBlank()
                && !"auto".equalsIgnoreCase(pythonExecutable)) {
            return List.of(List.of(pythonExecutable));
        }
        List<Path> venvCandidates = List.of(
                Path.of("verification", ".venv", "bin", "python3"),
                Path.of("verification", ".venv", "bin", "python"),
                Path.of("backend", "verification", ".venv", "bin", "python3"),
                Path.of("backend", "verification", ".venv", "bin", "python"),
                Path.of("verification", ".venv", "Scripts", "python.exe"),
                Path.of("backend", "verification", ".venv", "Scripts", "python.exe")
        );
        for (Path venv : venvCandidates) {
            Path resolved = venv.toAbsolutePath().normalize();
            if (Files.isRegularFile(resolved)) {
                return List.of(List.of(resolved.toString()));
            }
        }
        if (!System.getProperty("os.name").toLowerCase().contains("win")) {
            return List.of(List.of("python3"), List.of("python"));
        }
        List<List<String>> commands = new ArrayList<>();
        String localAppData = System.getenv("LOCALAPPDATA");
        if (localAppData != null && !localAppData.isBlank()) {
            Path installations = Path.of(localAppData, "Programs", "Python");
            if (Files.isDirectory(installations)) {
                try (var entries = Files.list(installations)) {
                    entries.map(directory -> directory.resolve("python.exe"))
                            .filter(Files::isRegularFile)
                            .sorted(Comparator.comparing(Path::toString).reversed())
                            .forEach(executable -> commands.add(List.of(executable.toString())));
                } catch (IOException error) {
                    log.debug("Could not inspect local Python installations", error);
                }
            }
        }
        commands.add(List.of("py", "-3"));
        commands.add(List.of("python"));
        return commands;
    }

    private Path resolveWorker() {
        List<Path> candidates = configuredWorkerPath == null || configuredWorkerPath.isBlank()
                ? List.of(Path.of("verification", "worker.py"), Path.of("backend", "verification", "worker.py"))
                : List.of(Path.of(configuredWorkerPath));
        for (Path candidate : candidates) {
            Path resolved = candidate.toAbsolutePath().normalize();
            if (Files.isRegularFile(resolved)) return resolved;
        }
        throw new DocumentVerificationException(
                "Backend verification worker is missing. Set VERIFICATION_WORKER_PATH to backend/verification/worker.py.");
    }

    public record QrResult(Boolean verified, Map<String, String> data, Boolean photoAvailable,
                           String certificate, String rawText, List<String> mismatchFields,
                           Boolean printedMismatch, String reason, String version,
                           String photoBase64) {
        public static QrResult unavailable(String reason) {
            return new QrResult(false, null, false, null, null, List.of(), null, reason, null, null);
        }

        public boolean matched() {
            return Boolean.TRUE.equals(verified) && Boolean.FALSE.equals(printedMismatch)
                    && data != null && Boolean.TRUE.equals(photoAvailable)
                    && mismatchFields != null && mismatchFields.isEmpty();
        }
    }

    public record PanQrResult(Boolean verified, Map<String, String> data, Boolean photoAvailable,
                              String photoBase64, Integer version, Boolean signatureVerified,
                              String rawText, String reason) {
        public static PanQrResult unavailable(String reason) {
            return new PanQrResult(false, null, false, null, null, false, null, reason);
        }
    }

    public record BarCodeResult(String codeText, String format, String reason) {
        public static BarCodeResult unavailable(String reason) {
            return new BarCodeResult(null, null, reason);
        }
    }

    public record SelfieResult(Double faceMatchScore, Double faceMatchThreshold, Boolean livenessPassed,
                               Double livenessScore, Double padScore, Boolean matched, String reason) {
        public static SelfieResult unavailable(String reason) {
            return new SelfieResult(null, null, false, null, null, false, reason);
        }
    }
}
