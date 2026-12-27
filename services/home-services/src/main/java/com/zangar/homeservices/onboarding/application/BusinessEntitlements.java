package com.zangar.homeservices.onboarding.application;

import com.zangar.homeservices.onboarding.infrastructure.BusinessEntitlementRepository;
import org.springframework.stereotype.Component;

@Component
public class BusinessEntitlements {
    public static final String BUSINESS_CLIENT = "zangar-business";
    private final BusinessEntitlementRepository entitlements;

    public BusinessEntitlements(BusinessEntitlementRepository entitlements) {
        this.entitlements = entitlements;
    }

    public boolean active(String subject) {
        return entitlements.active(subject);
    }
}
