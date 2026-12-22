package com.askvocate.backend.config;

import org.bson.Document;
import org.springframework.boot.health.contributor.Health;
import org.springframework.boot.health.contributor.HealthIndicator;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.stereotype.Component;

/**
 * Health check for the application's MongoDB database.
 *
 * <p>Spring Boot 4.1's built-in {@code MongoHealthIndicator} lists every
 * database visible to the user and runs {@code hello} against each one. Atlas
 * returns {@code local}, which database users are not allowed to read, so the
 * whole check reports DOWN even when the app database is healthy.
 *
 * <p>This bean deliberately reuses the built-in bean name, so the auto-configured
 * indicator backs off and only the application database is probed.
 */
@Component("mongoHealthIndicator")
public class MongoHealthIndicator implements HealthIndicator {

    private final MongoTemplate mongo;

    public MongoHealthIndicator(MongoTemplate mongo) {
        this.mongo = mongo;
    }

    @Override
    public Health health() {
        try {
            Document response = mongo.getDb().runCommand(new Document("hello", 1));
            return Health.up()
                    .withDetail("database", mongo.getDb().getName())
                    .withDetail("maxWireVersion", response.getInteger("maxWireVersion"))
                    .build();
        } catch (Exception error) {
            return Health.down()
                    .withDetail("database", mongo.getDb().getName())
                    .withDetail("error", error.getClass().getSimpleName())
                    .build();
        }
    }
}
