package com.askvocate.backend.service;

import com.askvocate.backend.exception.DocumentVerificationException;
import com.askvocate.backend.model.*;
import com.askvocate.backend.repository.SelfieVerificationRepository;
import com.askvocate.backend.repository.UserDocumentRepository;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import java.security.SecureRandom;

@Service
public class SelfieVerificationService {
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int MAX_ATTEMPTS_PER_HOUR = 5;
    private final DocumentVerificationService documents;
    private final UserDocumentRepository documentRepository;
    private final SelfieVerificationRepository selfies;
    private final MongoTemplate mongo;
    private final S3StorageService storageService;
    private final VisionVerificationClient vision;

    public SelfieVerificationService(DocumentVerificationService documents, UserDocumentRepository documentRepository,
            SelfieVerificationRepository selfies, MongoTemplate mongo, S3StorageService storageService,
            VisionVerificationClient vision) {
        this.documents = documents;
        this.documentRepository = documentRepository;
        this.selfies = selfies;
        this.mongo = mongo;
        this.storageService = storageService;
        this.vision = vision;
    }

    public SelfieVerification createChallenge(String userId) {
        documents.requireExistingLawyer(userId);
        UserDocument aadhaar = verifiedAadhaar(userId);
        if (selfies.existsByUserIdAndAadhaarDocumentIdAndAadhaarSubmissionTokenAndVerificationStatus(
                userId, aadhaar.getId(), aadhaar.getSubmissionToken(), VerificationStatus.VERIFIED)) {
            throw new DocumentVerificationException("Selfie is already verified for this Aadhaar submission.");
        }
        long recentAttempts = selfies.countByUserIdAndCreatedAtAfter(
                userId, Instant.now().minus(1, ChronoUnit.HOURS));
        if (recentAttempts >= MAX_ATTEMPTS_PER_HOUR) {
            throw new DocumentVerificationException(
                    "Too many selfie attempts. Please try again in about an hour.");
        }
        SelfieVerification attempt = new SelfieVerification();
        attempt.setUserId(userId);
        attempt.setAadhaarDocumentId(aadhaar.getId());
        attempt.setAadhaarSubmissionToken(aadhaar.getSubmissionToken());
        attempt.setChallengeId(UUID.randomUUID().toString());
        attempt.setExpectedTurn(RANDOM.nextBoolean() ? "left" : "right");
        attempt.setChallengeExpiresAt(Instant.now().plus(3, ChronoUnit.MINUTES));
        return selfies.save(attempt);
    }

    public SelfieVerification verify(String userId, String challengeId, MultipartFile center,
            MultipartFile turned, MultipartFile returned) {
        documents.requireExistingLawyer(userId);
        if (challengeId == null || challengeId.isBlank()) throw new DocumentVerificationException("Selfie challenge is required.");
        for (MultipartFile file : new MultipartFile[]{center, turned, returned}) {
            if (file == null || file.isEmpty() || file.getSize() > 10 * 1024 * 1024) {
                throw new DocumentVerificationException("All three selfie frames must be nonempty images under 10 MB.",
                        null, file == null ? null : file.getOriginalFilename());
            }
        }
        UserDocument aadhaar = verifiedAadhaar(userId);
        Instant now = Instant.now();
        Query claim = Query.query(Criteria.where("userId").is(userId).and("challengeId").is(challengeId)
                .and("aadhaarDocumentId").is(aadhaar.getId()).and("challengeConsumedAt").is(null)
                .and("aadhaarSubmissionToken").is(aadhaar.getSubmissionToken())
                .and("challengeExpiresAt").gt(now));
        SelfieVerification attempt = mongo.findAndModify(claim,
                new Update().set("challengeConsumedAt", now).set("updatedAt", now), SelfieVerification.class);
        if (attempt == null) throw new DocumentVerificationException("Selfie challenge is invalid, expired, or already used.");
        attempt.setChallengeConsumedAt(now);
        try {
            byte[] qrImage = null;
            byte[] qrPhoto = null;
            String qrFailure = "No signed Aadhaar QR matching the printed details was found.";
            // The QR photograph is stored once when the Aadhaar QR is verified.
            // Re-use it instead of re-downloading the card and re-verifying the QR.
            QrData qrData = aadhaar.getQrData();
            if (qrData != null && qrData.getPhotoPublicId() != null
                    && !qrData.getPhotoPublicId().isBlank()) {
                try {
                    qrPhoto = storageService.downloadBytes(qrData.getPhotoPublicId());
                } catch (Exception error) {
                    qrFailure = "Stored Aadhaar QR photo could not be read for selfie verification.";
                }
            }
            if (qrPhoto == null) {
                // Legacy records created before the QR photo was stored: fall back
                // to re-verifying the stored card image.
                List<StorageRef> references = new ArrayList<>(aadhaar.getStorageReferences());
                references.sort(Comparator.comparing(ref -> "back".equals(ref.getLabel()) ? 0 : 1));
                for (StorageRef reference : references) {
                    try {
                        byte[] candidate = storageService.downloadReference(reference);
                        VisionVerificationClient.QrResult qr = vision.verifyAadhaarQr(candidate,
                                aadhaar.getExtractedData(), aadhaar.getMaskedDocumentNumber());
                        if (qr.matched()) {
                            qrImage = candidate;
                            break;
                        }
                        if (qr.reason() != null) qrFailure = qr.reason();
                    } catch (Exception error) {
                        qrFailure = "Stored Aadhaar image could not be read for selfie verification.";
                    }
                }
            }
            List<byte[]> frames = List.of(center.getBytes(), turned.getBytes(), returned.getBytes());
            VisionVerificationClient.SelfieResult result;
            if (qrPhoto != null) {
                result = vision.verifySelfieWithPhoto(qrPhoto, frames, attempt.getExpectedTurn());
            } else {
                if (qrImage == null) throw new DocumentVerificationException(qrFailure);
                result = vision.verifySelfie(qrImage, frames, attempt.getExpectedTurn());
            }
            attempt.setFaceMatchScore(result.faceMatchScore());
            attempt.setFaceMatchThreshold(result.faceMatchThreshold());
            attempt.setLivenessPassed(result.livenessPassed());
            attempt.setLivenessScore(result.livenessScore());
            attempt.setPadScore(result.padScore());
            attempt.setFailureReason(result.reason());
            if (Boolean.TRUE.equals(result.matched())) {
                StorageRef uploaded = storageService.uploadSelfie(center,
                        "documents/SELFIE");
                attempt.setSelfieImageUrl(uploaded.getSecureUrl());
                attempt.setSelfiePublicId(uploaded.getPublicId());
                attempt.setVerificationStatus(VerificationStatus.VERIFIED);
                attempt.setVerifiedAt(Instant.now());
            } else {
                attempt.setVerificationStatus(VerificationStatus.FAILED);
            }
        } catch (Exception e) {
            attempt.setVerificationStatus(VerificationStatus.FAILED);
            attempt.setFailureReason(e instanceof DocumentVerificationException
                    ? e.getMessage() : "Selfie verification could not complete: " + e.getClass().getSimpleName());
        }
        attempt.setUpdatedAt(Instant.now());
        SelfieVerification saved = selfies.save(attempt);
        if (saved.getVerificationStatus() == VerificationStatus.VERIFIED) documents.refreshLawyerStatus(userId);
        return saved;
    }

    private UserDocument verifiedAadhaar(String userId) {
        return documentRepository.findByUserIdAndDocumentType(userId, DocumentType.AADHAAR)
                .filter(doc -> doc.getVerificationStatus() == VerificationStatus.VERIFIED
                        && Boolean.TRUE.equals(doc.getIsQrVerified())
                        && !Boolean.TRUE.equals(doc.getQrPrintedMismatch())
                        && doc.getId() != null
                        && doc.getSubmissionToken() != null
                        && doc.getStorageReferences() != null && !doc.getStorageReferences().isEmpty())
                .orElseThrow(() -> new DocumentVerificationException(
                        "Aadhaar front and back OCR and signed QR must be complete before selfie verification."));
    }
}
