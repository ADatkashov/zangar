package com.zangar.homeservices.notifications.infrastructure;

import java.io.IOException;
import java.util.zip.ZipException;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class FcmErrorClassificationTest {
    @Test
    void findsZipExceptionAnywhereInTheCauseChain() {
        var wrapped = new RuntimeException("outer", new IOException("mid", new ZipException("Not in GZIP format")));
        assertTrue(FcmProvider.hasCause(wrapped, ZipException.class));
    }

    @Test
    void doesNotMatchOtherFailures() {
        assertFalse(FcmProvider.hasCause(new IOException("network"), ZipException.class));
        assertFalse(FcmProvider.hasCause(null, ZipException.class));
    }

    @Test
    void topFramesNamesClassesAndMethodsOnlyNeverMessages() {
        var secret = "token-abc-secret";
        String frames = FcmProvider.topFrames(new RuntimeException("o", new ZipException(secret)), 3);
        assertTrue(frames.startsWith(ZipException.class.getName()));
        assertFalse(frames.contains(secret));
    }
}
