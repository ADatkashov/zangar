package com.zangar.platformcore.web;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Collection;
import java.util.HexFormat;
import java.util.List;

/**
 * The reconciliation checksum of an import, computable in PostgreSQL as well (resources/import): SHA-256 over one
 * line per row, fields joined by U+001F, each line ended by LF, lines ordered by their first field (the row key).
 */
public final class Checksum {
    private Checksum() { }

    public static String of(Collection<List<String>> rows) {
        StringBuilder text = new StringBuilder();
        rows.stream().sorted(java.util.Comparator.comparing((List<String> row) -> row.getFirst()))
                .forEach(row -> text.append(String.join("\u001f", row)).append('\n'));
        return sha256(text.toString());
    }

    public static String sha256(String text) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
