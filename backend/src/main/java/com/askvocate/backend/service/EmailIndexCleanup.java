package com.askvocate.backend.service;

import com.mongodb.client.result.UpdateResult;
import org.bson.Document;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.aggregation.Aggregation;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/**
 * Clears account email values that would block the unique email indexes.
 *
 * <p>Profiles created without an email were persisted with an explicit BSON {@code null}
 * (and older rows may hold a blank string). A sparse unique index still indexes
 * explicit nulls, so a second such row in one collection makes index creation fail with
 * a duplicate-key error. Removing the empty field is safe: a partial index on string
 * emails then simply skips those accounts.
 *
 * <p>Genuine duplicate non-empty emails are <b>not</b> deleted automatically. They are
 * reported with their document ids so an operator can merge or remove the accounts.
 *
 * <p>Runs after the document consolidation and before
 * {@link com.askvocate.backend.config.IndexInitializer}.
 */
@Component
@Order(50)
public class EmailIndexCleanup implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(EmailIndexCleanup.class);

    static final List<String> COLLECTIONS = List.of(
            "clients", "lawyers_fresher", "lawyers_experienced");

    private static final int MAX_REPORTED_DUPLICATES = 10;

    private final MongoTemplate mongo;

    public EmailIndexCleanup(MongoTemplate mongo) {
        this.mongo = mongo;
    }

    @Override
    public void run(ApplicationArguments args) {
        for (String collection : COLLECTIONS) {
            clearEmptyEmails(collection);
            reportDuplicateEmails(collection);
        }
    }

    private void clearEmptyEmails(String collection) {
        // {email: null} also matches missing fields; unsetting a missing field is a no-op.
        UpdateResult nulls = mongo.updateMulti(
                Query.query(Criteria.where("email").is(null)),
                new Update().unset("email"), collection);
        UpdateResult blanks = mongo.updateMulti(
                Query.query(Criteria.where("email").is("")),
                new Update().unset("email"), collection);

        long cleared = nulls.getModifiedCount() + blanks.getModifiedCount();
        if (cleared > 0) {
            log.info("Cleared {} empty email field(s) in {}", cleared, collection);
        }
    }

    private void reportDuplicateEmails(String collection) {
        Aggregation duplicates = Aggregation.newAggregation(
                Aggregation.match(Criteria.where("email").exists(true).ne(null)),
                Aggregation.group("email").count().as("count"),
                Aggregation.match(Criteria.where("count").gt(1)));

        List<Document> groups = mongo.aggregate(duplicates, collection, Document.class)
                .getMappedResults();
        if (groups.isEmpty()) return;

        List<List<Object>> accounts = new ArrayList<>();
        for (Document group : groups.subList(0, Math.min(groups.size(), MAX_REPORTED_DUPLICATES))) {
            String email = group.getString("_id");
            List<Object> ids = mongo.find(
                            Query.query(Criteria.where("email").is(email)),
                            Document.class, collection)
                    .stream().map(row -> row.get("_id")).toList();
            accounts.add(ids);
        }
        log.error("{} duplicate email value(s) remain in {}. The unique email index cannot be "
                        + "created until these accounts are merged or removed. Account ids: {}",
                groups.size(), collection, accounts);
    }
}
