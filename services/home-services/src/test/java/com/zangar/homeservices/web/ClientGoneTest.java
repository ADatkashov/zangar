package com.zangar.homeservices.web;

import java.io.IOException;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.converter.HttpMessageNotWritableException;
import static org.assertj.core.api.Assertions.assertThat;

/** A closed client connection gets no error answer; a real serialization bug is still a 500. */
class ClientGoneTest {
    private final GlobalExceptionHandler handler = new GlobalExceptionHandler(null);

    @Test
    void aClosedConnectionIsNotAServerError() {
        var gone = new HttpMessageNotWritableException("write failed", new IOException("Broken pipe"));
        assertThat(handler.notWritable(gone)).isNull();
    }

    @Test
    void anUnserializableAnswerStillIs() {
        var bug = new HttpMessageNotWritableException("write failed", new IllegalStateException("no serializer"));
        assertThat(handler.notWritable(bug).getStatusCode()).isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR);
    }
}
