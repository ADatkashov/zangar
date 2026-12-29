package com.zangar.beauty.clientcontact.domain;

/**
 * What a salon may know about the person it serves. Only the masked phone exists here; the record deliberately
 * prints nothing personal.
 *
 * @param source {@code account} (from the client's sign-in) or {@code salon} (typed by the salon, unverified)
 */
public record ClientContact(String name, String phoneMasked, String source) {
    public static final ClientContact NONE = new ClientContact(null, null, null);
    private static final int MAX_NAME = 120;
    private static final int MIN_DIGITS = 8;
    private static final int MAX_DIGITS = 15;

    public static ClientContact of(String name, String phone, String source) {
        String shownName = name == null || name.isBlank() ? null : name.strip();
        if (shownName != null && shownName.length() > MAX_NAME) shownName = shownName.substring(0, MAX_NAME);
        String masked = mask(phone);
        return shownName == null && masked == null ? NONE : new ClientContact(shownName, masked, source);
    }

    /** "+77011234567" becomes "+7 *** *** 45 67"; anything that is not a full number becomes nothing. */
    public static String mask(String phone) {
        if (phone == null) return null;
        String digits = phone.replaceAll("[\\s()\\-]", "");
        if (digits.startsWith("+")) digits = digits.substring(1);
        if (!digits.matches("[0-9]{" + MIN_DIGITS + "," + MAX_DIGITS + "}")) return null;
        int end = digits.length();
        return "+" + digits.charAt(0) + " *** *** " + digits.substring(end - 4, end - 2) + " " + digits.substring(end - 2);
    }

    @Override
    public String toString() {
        return "ClientContact[source=" + source + "]";
    }
}
