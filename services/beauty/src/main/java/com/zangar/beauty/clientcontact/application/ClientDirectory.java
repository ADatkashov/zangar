package com.zangar.beauty.clientcontact.application;

import com.zangar.beauty.clientcontact.domain.ClientContact;
import com.zangar.beauty.clientcontact.infrastructure.UserInfoClient;
import java.util.List;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

/**
 * The signed-in client's own name and verified phone, read with their token from the identity provider. Access
 * tokens carry neither, and a number sent by the app would prove nothing. Without the consented scopes, or when the
 * provider does not answer, the booking simply has no contact.
 */
@Service
public class ClientDirectory {
    private static final List<String> SCOPES = List.of("zangar-profile", "zangar-phone");

    private final UserInfoClient userInfo;

    ClientDirectory(UserInfoClient userInfo) {
        this.userInfo = userInfo;
    }

    public ClientContact contactOf(Jwt jwt) {
        String scope = jwt.getClaimAsString("scope");
        if (scope == null || List.of(scope.split(" ")).stream().noneMatch(SCOPES::contains)) return ClientContact.NONE;
        return userInfo.fetch(jwt.getTokenValue())
                .filter(info -> jwt.getSubject().equals(info.subject()))
                .map(info -> ClientContact.of(info.name(), info.verifiedPhone(), "account"))
                .orElse(ClientContact.NONE);
    }
}
