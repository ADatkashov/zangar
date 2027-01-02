package com.zangar.homeservices.marketing.domain.providers;

import java.util.Optional;

/** The phone number or e-mail address of a recipient for one channel. */
public interface RecipientDirectory {
    Optional<String> address(String subject, String channel);
}
