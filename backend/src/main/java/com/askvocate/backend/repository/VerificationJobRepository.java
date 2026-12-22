package com.askvocate.backend.repository;

import com.askvocate.backend.model.VerificationJob;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface VerificationJobRepository extends MongoRepository<VerificationJob, String> {

    Optional<VerificationJob> findFirstByUserIdAndIdempotencyKeyOrderByCreatedAtDesc(
            String userId, String idempotencyKey);
}
