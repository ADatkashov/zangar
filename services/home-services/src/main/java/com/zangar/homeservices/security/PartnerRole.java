package com.zangar.homeservices.security;

/** Role of a member inside one business (ADR 015). Stored in {@code partner_member.role}; never taken from a token. */
public enum PartnerRole { OWNER, MANAGER, STAFF, VIEWER }
