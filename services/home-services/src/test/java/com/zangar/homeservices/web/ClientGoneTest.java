package com.zangar.homeservices.web;

import java.io.IOException;
import org.junit.jupiter.api.Test;
import org.springframework.http.converter.HttpMessageNotWritableException;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** A closed client connection gets no error answer; a real serialization bug is still a 500. */
class ClientGoneTest {
    @RestController
    static class Failing {
        @GetMapping("/gone")
        String gone() {
            throw new HttpMessageNotWritableException("write failed", new IOException("Broken pipe"));
        }

        @GetMapping("/bug")
        String bug() {
            throw new HttpMessageNotWritableException("write failed", new IllegalStateException("no serializer"));
        }
    }

    private final MockMvc mvc = MockMvcBuilders.standaloneSetup(new Failing())
            .setControllerAdvice(new GlobalExceptionHandler(null)).build();

    @Test
    void aClosedConnectionIsNotAServerError() throws Exception {
        // Untouched response: the advice claimed the exception and wrote nothing.
        mvc.perform(get("/gone")).andExpect(status().isOk()).andExpect(content().string(""));
    }

    @Test
    void anUnserializableAnswerStillIs() throws Exception {
        mvc.perform(get("/bug")).andExpect(status().isInternalServerError());
    }
}
