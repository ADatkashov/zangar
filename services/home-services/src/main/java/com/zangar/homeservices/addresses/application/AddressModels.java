package com.zangar.homeservices.addresses.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.UUID;

/** A saved address: what the owner sends and what is returned. */
public final class AddressModels {
    private AddressModels() {}

    public record AddressView(UUID id, String label, String street, String apartment, Double latitude, Double longitude, String entrance, String floor, String comment) {}

    public record AddressInput(@Size(max = 40) String label, @NotBlank @Size(max = 200) String street, @Size(max = 20) String apartment,
                        @jakarta.validation.constraints.DecimalMin("-90.0") @jakarta.validation.constraints.DecimalMax("90.0") Double latitude,
                        @jakarta.validation.constraints.DecimalMin("-180.0") @jakarta.validation.constraints.DecimalMax("180.0") Double longitude,
                        @Size(max = 20) String entrance, @Size(max = 20) String floor, @Size(max = 300) String comment) {}
}
