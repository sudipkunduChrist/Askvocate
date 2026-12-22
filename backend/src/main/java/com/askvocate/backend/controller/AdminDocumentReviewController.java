package com.askvocate.backend.controller;

import com.askvocate.backend.model.*;
import com.askvocate.backend.repository.UserDocumentRepository;
import com.askvocate.backend.service.AppSessionService;
import com.askvocate.backend.service.S3StorageService;
import com.askvocate.backend.service.DocumentVerificationService;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.*;
import java.util.stream.Collectors;

/** Admin-only document review queue for every document type that requires manual review. */
@RestController
@RequestMapping("/api/admin/verification/documents")
public class AdminDocumentReviewController {

    private final DocumentVerificationService verification;
    private final UserDocumentRepository documents;
    private final AppSessionService sessions;
    private final S3StorageService storageService;

    public AdminDocumentReviewController(DocumentVerificationService verification,
            UserDocumentRepository documents, AppSessionService sessions,
            S3StorageService storageService) {
        this.verification = verification;
        this.documents = documents;
        this.sessions = sessions;
        this.storageService = storageService;
    }

    public record AdminDocumentResponse(
            String id, String userId, DocumentType documentType,
            VerificationStatus verificationStatus, String maskedDocumentNumber, String panNumber,
            Map<String, String> extractedData,
            List<String> crossDocumentMismatchFields, List<String> verificationFlags,
            String institutionCanonicalName, String institutionMatchType,
            Double institutionMatchScore, Boolean courseApproved, Boolean approvalValid,
            String bciRegistryVersion,
            List<ReviewChecklistItem> reviewChecklistItems, Map<String, Boolean> reviewChecklist,
            Boolean requiresManualReview,
            String manualReviewReason, String failureReason, String reviewedBy,
            Instant reviewedAt, String reviewDecision, String reviewNotes,
            List<StorageRef> images, Map<String, String> aadhaarQrData,
            Map<String, String> panQrData, Boolean isPanQrVerified, String panQrPhotoUrl,
            Instant submittedAt, Instant verifiedAt) {}

    public record ReviewChecklistItem(String key, String label) {}

    @GetMapping("/pending")
    public ResponseEntity<List<AdminDocumentResponse>> pending(
            @RequestParam(value = "type", required = false) String type,
            @RequestParam(value = "page", defaultValue = "0") int page,
            @RequestParam(value = "size", defaultValue = "100") int size) {
        int safePage = Math.max(0, page);
        int safeSize = Math.min(Math.max(1, size), 500);
        Pageable pageable = PageRequest.of(safePage, safeSize,
                Sort.by(Sort.Direction.DESC, "updatedAt"));
        Page<UserDocument> result = type == null || type.isBlank()
                ? documents.findByRequiresManualReviewTrue(pageable)
                : documents.findByRequiresManualReviewTrueAndDocumentType(parseType(type), pageable);

        // One batched Aadhaar lookup for the whole page instead of one query per row.
        Map<String, QrData> aadhaarByUser = aadhaarQrByUser(result.getContent());
        List<AdminDocumentResponse> body = result.getContent().stream()
                .map(doc -> toResponse(doc, aadhaarByUser.get(doc.getUserId())))
                .toList();
        return ResponseEntity.ok()
                .header("X-Total-Count", Long.toString(result.getTotalElements()))
                .header("X-Page", Integer.toString(result.getNumber()))
                .header("X-Page-Size", Integer.toString(result.getSize()))
                .body(body);
    }

    private Map<String, QrData> aadhaarQrByUser(List<UserDocument> page) {
        Set<String> userIds = page.stream()
                .map(UserDocument::getUserId)
                .filter(id -> id != null && !id.isBlank())
                .collect(Collectors.toSet());
        if (userIds.isEmpty()) return Map.of();
        Map<String, QrData> result = new HashMap<>();
        for (UserDocument aadhaar : documents.findByUserIdInAndDocumentType(userIds, DocumentType.AADHAAR)) {
            if (aadhaar.getQrData() != null) {
                result.putIfAbsent(aadhaar.getUserId(), aadhaar.getQrData());
            }
        }
        return result;
    }

    private AdminDocumentResponse toResponse(UserDocument doc) {
        QrData qrData = documents.findByUserIdAndDocumentType(doc.getUserId(), DocumentType.AADHAAR)
                .map(UserDocument::getQrData)
                .orElse(null);
        return toResponse(doc, qrData);
    }

    @GetMapping("/{id}")
    public AdminDocumentResponse get(@PathVariable String id) {
        return toResponse(documents.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Document not found.")));
    }

    @PostMapping("/{id}/approve")
    public AdminDocumentResponse approve(@RequestHeader("Authorization") String authorization,
            @PathVariable String id, @RequestBody(required = false) Map<String, Object> body) {
        String adminId = sessions.requireAdmin(authorization).userId();
        return toResponse(verification.approveDocument(id, adminId,
                stringValue(body, "notes"), checklist(body)));
    }

    @PostMapping("/{id}/reject")
    public AdminDocumentResponse reject(@RequestHeader("Authorization") String authorization,
            @PathVariable String id, @RequestBody(required = false) Map<String, Object> body) {
        String adminId = sessions.requireAdmin(authorization).userId();
        return toResponse(verification.rejectDocument(id, adminId, stringValue(body, "reason")));
    }

    private String stringValue(Map<String, Object> body, String key) {
        if (body == null) return null;
        Object value = body.get(key);
        return value == null ? null : String.valueOf(value);
    }

    /** Accepts {@code {"checklist": {"degree_is_llb": true, ...}}}. */
    private Map<String, Boolean> checklist(Map<String, Object> body) {
        if (body == null || !(body.get("checklist") instanceof Map<?, ?> raw)) return Map.of();
        Map<String, Boolean> values = new LinkedHashMap<>();
        raw.forEach((key, value) -> {
            if (key != null) values.put(String.valueOf(key), Boolean.parseBoolean(String.valueOf(value)));
        });
        return values;
    }

    private List<ReviewChecklistItem> reviewChecklistItems(DocumentType type) {
        if (type != DocumentType.DEGREE_CERTIFICATE) return List.of();
        return List.of(
                new ReviewChecklistItem("degree_is_llb", "Degree is LL.B. / B.A. LL.B."),
                new ReviewChecklistItem("final_or_provisional",
                        "Document is Final or Provisional (with seal & signature)."),
                new ReviewChecklistItem("name_matches_kyc", "Name matches KYC."),
                new ReviewChecklistItem("university_bci_recognized", "University is BCI-recognized."),
                new ReviewChecklistItem("course_bci_recognized",
                        "Course and approval year are BCI-recognized."),
                new ReviewChecklistItem("foreign_equivalence",
                        "(If Foreign) BCI Equivalence Certificate provided.")
        );
    }

    private DocumentType parseType(String type) {
        try {
            return DocumentType.valueOf(type.toUpperCase().trim());
        } catch (IllegalArgumentException error) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid document type.");
        }
    }

    private AdminDocumentResponse toResponse(UserDocument doc, QrData aadhaarQr) {
        Map<String, String> qr = new LinkedHashMap<>();
        if (aadhaarQr != null) {
            putIfPresent(qr, "name", aadhaarQr.getName());
            putIfPresent(qr, "dob", aadhaarQr.getDob());
            putIfPresent(qr, "gender", aadhaarQr.getGender());
            putIfPresent(qr, "address", aadhaarQr.getAddress());
            putIfPresent(qr, "pincode", aadhaarQr.getPincode());
            putIfPresent(qr, "aadhaarLast4", aadhaarQr.getAadhaarLast4());
        }
        List<StorageRef> images = doc.getStorageReferences() == null ? List.of()
                : doc.getStorageReferences().stream().map(ref -> {
                    String publicId = ref.getPublicId();
                    if (publicId != null && !publicId.isBlank()) {
                        return new StorageRef(publicId, storageService.getSignedUrl(publicId), ref.getLabel());
                    }
                    return ref;
                }).toList();

        String panPhotoUrl = doc.getPanQrPhotoUrl();
        if (doc.getPanQrPhotoPublicId() != null && !doc.getPanQrPhotoPublicId().isBlank()) {
            panPhotoUrl = storageService.getSignedUrl(doc.getPanQrPhotoPublicId());
        }

        return new AdminDocumentResponse(
                doc.getId(), doc.getUserId(), doc.getDocumentType(), doc.getVerificationStatus(),
                doc.getMaskedDocumentNumber(), doc.getPanNumber(),
                doc.getExtractedData() == null ? Map.of() : doc.getExtractedData(),
                doc.getCrossDocumentMismatchFields(), doc.getVerificationFlags(),
                doc.getInstitutionCanonicalName(), doc.getInstitutionMatchType(),
                doc.getInstitutionMatchScore(), doc.getCourseApproved(), doc.getApprovalValid(),
                doc.getBciRegistryVersion(),
                reviewChecklistItems(doc.getDocumentType()), doc.getReviewChecklist(),
                Boolean.TRUE.equals(doc.getRequiresManualReview()),
                doc.getManualReviewReason(), doc.getFailureReason(),
                doc.getReviewedBy(), doc.getReviewedAt(), doc.getReviewDecision(), doc.getReviewNotes(),
                images,
                qr, doc.getPanQrData(), Boolean.TRUE.equals(doc.getIsPanQrVerified()),
                panPhotoUrl, doc.getCreatedAt(), doc.getVerifiedAt());
    }

    private void putIfPresent(Map<String, String> values, String key, String value) {
        if (value != null && !value.isBlank()) values.put(key, value);
    }
}
