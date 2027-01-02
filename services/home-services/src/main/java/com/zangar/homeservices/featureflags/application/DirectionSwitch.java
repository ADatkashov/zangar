package com.zangar.homeservices.featureflags.application;

/** Whether the Home Services direction takes new business (platform flag {@code home_services.enabled}, ADR-023). */
public interface DirectionSwitch {
    boolean isOpen();
}
