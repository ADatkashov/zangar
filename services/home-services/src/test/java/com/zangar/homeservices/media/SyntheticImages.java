package com.zangar.homeservices.media;

import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;

/** Hand-built images carrying a recognisable fake location in their metadata. */
public final class SyntheticImages {
    public static final String SECRET = "GPS-51.1N-71.4E";

    private SyntheticImages() {}

    public static byte[] bytes(Object... parts) {
        var out = new ByteArrayOutputStream();
        for (Object p : parts) {
            if (p instanceof Integer i) out.write(i);
            else if (p instanceof String s) out.writeBytes(s.getBytes(StandardCharsets.ISO_8859_1));
            else out.writeBytes((byte[]) p);
        }
        return out.toByteArray();
    }

    /** Little-endian TIFF with an orientation entry and trailing private text. */
    public static byte[] tiff(int orientation) {
        return bytes("II*\0", 8, 0, 0, 0, 1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0, 0, 0, 0, 0, SECRET);
    }

    public static byte[] segment(int marker, Object... body) {
        byte[] b = bytes(body);
        return bytes(0xFF, marker, (b.length + 2) >> 8, (b.length + 2) & 0xFF, b);
    }

    public static byte[] jpeg(int orientation) {
        return bytes(0xFF, 0xD8, segment(0xE0, "JFIF\0", 1, 2), segment(0xE1, "Exif\0\0", tiff(orientation)),
                segment(0xE1, "http://ns.adobe.com/xap/1.0/\0", SECRET), segment(0xE2, "ICC_PROFILE\0", "icc-data"),
                segment(0xED, SECRET), segment(0xFE, SECRET), segment(0xDB, 0, 1), segment(0xDA, 1, 2),
                0x11, 0xFF, 0, 0x22, 0xFF, 0xD0, 0x33, 0xFF, 0xD9, "trailer " + SECRET);
    }

    public static byte[] chunk(String type, Object... body) {
        byte[] b = bytes(body);
        return bytes(ByteBuffer.allocate(4).putInt(b.length).array(), type, b, "crc!");
    }

    public static byte[] png(int orientation) {
        return bytes(0x89, "PNG\r\n", 0x1A, "\n", chunk("IHDR", "header-13-byt"), chunk("iCCP", "profile"),
                chunk("eXIf", tiff(orientation)), chunk("tEXt", SECRET), chunk("IDAT", "pixels"), chunk("IEND"), SECRET);
    }

    public static byte[] riffChunk(String type, byte[] b) {
        return bytes(type, ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(b.length).array(), b, (b.length & 1) == 1 ? bytes(0) : bytes());
    }

    public static byte[] webp(int orientation) {
        byte[] body = bytes("WEBP", riffChunk("VP8X", bytes(0x2C, 0, 0, 0, 0, 0, 0, 0, 0, 0)), riffChunk("ICCP", bytes("icc")),
                riffChunk("VP8 ", bytes("pixels")), riffChunk("EXIF", tiff(orientation)), riffChunk("XMP ", bytes(SECRET)));
        return riffChunk("RIFF", body);
    }
}
