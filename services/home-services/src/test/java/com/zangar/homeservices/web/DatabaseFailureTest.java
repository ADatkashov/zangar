package com.zangar.homeservices.web;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

class DatabaseFailureTest {
    @Test void poolFailureIsUnavailableAndDoesNotInstructClientsToReplayWrites() {
        var response = new GlobalExceptionHandler(e -> {}).databaseUnavailable();
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.SERVICE_UNAVAILABLE);
        assertThat(response.getHeaders().getFirst("Retry-After")).isNull();
        assertThat(response.getBody().code()).isEqualTo("database_unavailable");
    }

    @Test void unexpectedErrorDoesNotExposeTheExceptionMessage() {
        var response = new GlobalExceptionHandler(e -> {}).unexpected(new IllegalStateException("private-marker"));
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR);
        assertThat(response.getBody().toString()).doesNotContain("private-marker");
    }
}
