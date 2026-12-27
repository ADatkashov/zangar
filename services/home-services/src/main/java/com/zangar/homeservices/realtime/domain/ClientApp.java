package com.zangar.homeservices.realtime.domain;

/** Which of the four applications a realtime session belongs to. */
public enum ClientApp {
    CLIENT, BUSINESS, PRO, CONTROL;

    public String code() { return name().toLowerCase(java.util.Locale.ROOT); }
}
