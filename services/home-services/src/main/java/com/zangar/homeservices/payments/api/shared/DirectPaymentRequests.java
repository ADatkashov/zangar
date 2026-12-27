package com.zangar.homeservices.payments.api.shared;

import com.zangar.homeservices.payments.domain.DirectMethods;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** Request bodies that two roles send with the same meaning. */
public final class DirectPaymentRequests {
    private DirectPaymentRequests() {}

    public record Reason(@NotBlank @Size(max = 500) String reason) {}

    public record ConfirmReceipt(@NotNull @Min(1) Integer amountTenge, @NotNull @Pattern(regexp = DirectMethods.REGEX) String method) {}
}
