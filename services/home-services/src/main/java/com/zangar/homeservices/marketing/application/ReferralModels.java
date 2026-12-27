package com.zangar.homeservices.marketing.application;

import java.util.UUID;

/** Inputs and results of the referral use cases. */
public final class ReferralModels {
    private ReferralModels() {}

    public record Program(long referrerRewardTenge, long refereeRewardTenge, long minOrderTenge, int maxRewardedPerReferrer,
                          int rewardValidDays, String updatedBy, String updatedAt) {}

    public record ProgramInput(long referrerRewardTenge, long refereeRewardTenge, long minOrderTenge, int maxRewardedPerReferrer,
                               int rewardValidDays) {}

    public record MyReferral(String code, long attached, long rewarded, Program terms, boolean attachedToReferrer) {}

    public record ReferralView(UUID id, String status, String referrerHash, String refereeHash, UUID qualifyingOrderId, String revokeReason,
                               String createdAt, String qualifiedAt) {}
}
