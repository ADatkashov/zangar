package com.zangar.homeservices.marketing.domain;

import com.zangar.homeservices.web.ApiException;
import java.security.SecureRandom;
import org.springframework.http.HttpStatus;

/** Referral program limits and code format. */
public final class ReferralRules {
    private static final String ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    private static final SecureRandom RANDOM = new SecureRandom();

    private ReferralRules() {}

    public static void validateProgram(long referrerRewardTenge, long refereeRewardTenge, long minOrderTenge,
                                       int maxRewardedPerReferrer, int rewardValidDays) {
        if (referrerRewardTenge < 0 || refereeRewardTenge < 0 || minOrderTenge < 0) throw invalid();
        if (maxRewardedPerReferrer < 1 || maxRewardedPerReferrer > 1000 || rewardValidDays < 1 || rewardValidDays > 365) throw invalid();
        // A reward may not exceed the smallest order that unlocks it, so the program cannot pay out more than it earns on the first order.
        if (minOrderTenge > 0 && Math.max(referrerRewardTenge, refereeRewardTenge) > minOrderTenge) throw invalid();
    }

    public static String randomCode(int length) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < length; i++) sb.append(ALPHABET.charAt(RANDOM.nextInt(ALPHABET.length())));
        return sb.toString();
    }

    private static ApiException invalid() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_referral_program", "Invalid referral program settings");
    }
}
