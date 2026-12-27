package com.zangar.beauty.security;

/** Authorization expressions shared by endpoints that serve every platform role. */
public final class PlatformRoles {
    private PlatformRoles() {}

    public static final String ANY_ROLE =
            "hasAnyAuthority('ROLE_consumer','ROLE_business','ROLE_pro','ROLE_control')";
}
