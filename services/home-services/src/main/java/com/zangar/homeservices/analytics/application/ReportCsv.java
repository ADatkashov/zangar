package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.analytics.application.ReportModels.Export;
import java.nio.charset.StandardCharsets;
import java.util.List;

/** RFC 4180 CSV with a UTF-8 BOM (so Excel reads Cyrillic) and spreadsheet-formula neutralisation for text cells. */
public final class ReportCsv {
    private ReportCsv() {}

    public static byte[] render(Export export) {
        return render(export.header(), export.rows());
    }

    public static byte[] render(List<String> header, List<List<Object>> rows) {
        StringBuilder sb = new StringBuilder("\uFEFF");
        line(sb, header.stream().map(h -> (Object) h).toList());
        for (List<Object> row : rows) line(sb, row);
        return sb.toString().getBytes(StandardCharsets.UTF_8);
    }

    private static void line(StringBuilder sb, List<Object> cells) {
        for (int i = 0; i < cells.size(); i++) {
            if (i > 0) sb.append(',');
            sb.append(cell(cells.get(i)));
        }
        sb.append("\r\n");
    }

    static String cell(Object value) {
        if (value == null) return "";
        if (value instanceof Number || value instanceof Boolean) return value.toString();
        String s = value.toString();
        // A text cell that a spreadsheet could read as a formula is prefixed with an apostrophe (CSV injection).
        if (!s.isEmpty() && "=+-@\t\r".indexOf(s.charAt(0)) >= 0) s = "'" + s;
        if (s.contains(",") || s.contains("\"") || s.contains("\n") || s.contains("\r")) s = "\"" + s.replace("\"", "\"\"") + "\"";
        return s;
    }
}
