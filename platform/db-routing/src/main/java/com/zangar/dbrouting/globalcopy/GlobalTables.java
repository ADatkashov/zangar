package com.zangar.dbrouting.globalcopy;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/** The domain tables bound for platform_db, read from {@code zangar-routing/global-tables.txt}. */
public final class GlobalTables {
    private static final String RESOURCE = "/zangar-routing/global-tables.txt";

    private GlobalTables() { }

    /** Table names of one domain in file order; personal data only when asked for. */
    public static List<String> of(String domain, boolean includePersonal) {
        List<String> tables = new ArrayList<>();
        try (InputStream stream = GlobalTables.class.getResourceAsStream(RESOURCE)) {
            for (String line : new String(stream.readAllBytes(), StandardCharsets.UTF_8).lines().toList()) {
                String[] parts = line.split(" ");
                if (!line.startsWith("#") && parts[0].equals(domain)
                        && (includePersonal || parts[2].equals("reference"))) {
                    tables.add(parts[1]);
                }
            }
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        return tables;
    }
}
