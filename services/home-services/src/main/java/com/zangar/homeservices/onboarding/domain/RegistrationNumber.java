package com.zangar.homeservices.onboarding.domain;

/** Kazakhstan BIN/IIN checksum. This checks input integrity, never registry ownership. */
public final class RegistrationNumber {
    private RegistrationNumber() {}

    public static boolean valid(String value) {
        if (value == null || !value.matches("[0-9]{12}")) return false;
        int checksum = checksum(value, 0);
        if (checksum == 10) checksum = checksum(value, 2);
        return checksum == value.charAt(11) - '0' && !value.equals("000000000000");
    }

    private static int checksum(String value, int shift) {
        int sum = 0;
        for (int i = 0; i < 11; i++) {
            sum += (value.charAt(i) - '0') * ((i + shift) % 11 + 1);
        }
        return sum % 11;
    }
}
