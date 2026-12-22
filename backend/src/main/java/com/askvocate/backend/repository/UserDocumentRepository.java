package com.askvocate.backend.repository;

import com.askvocate.backend.model.DocumentType;
import com.askvocate.backend.model.UserDocument;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * Spring Data MongoDB repository for {@link UserDocument} entities.
 * 
 * <p>All queries are scoped by {@code userId} to enforce per-user data isolation.
 */
@Repository
public interface UserDocumentRepository extends MongoRepository<UserDocument, String> {

    /** Find all verification documents belonging to a user. */
    List<UserDocument> findByUserId(String userId);

    /** Find a specific document type for a user. */
    Optional<UserDocument> findByUserIdAndDocumentType(String userId, DocumentType documentType);

    /** Check whether a user already has a verification record for a given document type. */
    boolean existsByUserIdAndDocumentType(String userId, DocumentType documentType);

    /** Find a document by its keyed PAN digest for duplicate detection. */
    Optional<UserDocument> findByPanNumberHash(String panNumberHash);
    Optional<UserDocument> findByEnrollmentNumberHash(String enrollmentNumberHash);

    /** Page through documents that are waiting for manual review. */
    Page<UserDocument> findByRequiresManualReviewTrue(Pageable pageable);

    /** Page through manual-review documents of one type. */
    Page<UserDocument> findByRequiresManualReviewTrueAndDocumentType(DocumentType documentType,
                                                                     Pageable pageable);

    /** Batch lookup used by the review queue to avoid one Aadhaar query per row. */
    List<UserDocument> findByUserIdInAndDocumentType(Collection<String> userIds, DocumentType documentType);
}
