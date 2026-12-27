package com.zangar.homeservices.partners.domain;

import java.util.UUID;

/** A caller's place in one business: the tenant and the role held in it. */
public record Membership(UUID partnerId, PartnerRole role) {}
