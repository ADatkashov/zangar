package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.catalog.application.control.ControlCatalogMediaService;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/**
 * The "verified" badge clients see is the existing specialist flag. Only an identity decision moves it; qualification and
 * company checks are records without a public badge.
 */
@Component
class VerificationBadge {
    private final ControlCatalogMediaService catalog;

    VerificationBadge(ControlCatalogMediaService catalog) {
        this.catalog = catalog;
    }

    private static boolean carriesBadge(Request request) {
        return "specialist".equals(request.subjectType()) && "IDENTITY".equals(request.type());
    }

    void decided(Jwt operator, Request request, boolean verified) {
        if (carriesBadge(request)) catalog.verify(operator, request.subjectId(), verified);
    }

    void expired(Request request) {
        if (carriesBadge(request)) catalog.expireVerification(request.subjectId());
    }
}
