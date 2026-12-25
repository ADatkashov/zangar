package com.zangar.homeservices.partners.domain;

/** What a member may do inside a business (ADR 015 matrix). Scoped rights for STAFF are separate permissions (BOOKINGS_READ = own assigned bookings, BOOKINGS_READ_ALL = the whole company's). */
public enum Permission {
    OFFERS_READ, OFFERS_WRITE,
    SCHEDULE_READ, SCHEDULE_WRITE, SCHEDULE_WRITE_OWN,
    BOOKINGS_READ, BOOKINGS_READ_ALL, BOOKINGS_WRITE, BOOKINGS_WRITE_ASSIGNED, BOOKINGS_COMPLETE,
    DISPUTES_READ, DISPUTES_WRITE,
    FINANCE_READ, FINANCE_WRITE,
    PAYMENTS_CONFIRM,
    MEMBERS_MANAGE, MEMBERS_INVITE_LOW,
    PROFILE_READ, PROFILE_WRITE
}
