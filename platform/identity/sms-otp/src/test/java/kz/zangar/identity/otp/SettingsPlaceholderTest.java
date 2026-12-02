package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;
import org.junit.jupiter.api.Test;

class SettingsPlaceholderTest {
    @Test void terraformPlaceholderPepperIsRefusedAtStartup() {
        assertThrows(IllegalStateException.class, () -> Settings.rejectPlaceholder("unset-run-identity-render-secrets"));
        assertThrows(IllegalStateException.class, () -> Settings.rejectPlaceholder("  UNSET-anything-long-enough-to-pass-32-chars"));
    }

    @Test void realPepperAndMissingValueAreNotMistakenForPlaceholders() {
        assertDoesNotThrow(() -> Settings.rejectPlaceholder("kJ8s2LqP0xTt7vN3mYw9ZcB4eRdH6uA1fGiO5pX2"));
        assertDoesNotThrow(() -> Settings.rejectPlaceholder(null));   // missing is handled by the existing "required outside local" rule
    }
}
