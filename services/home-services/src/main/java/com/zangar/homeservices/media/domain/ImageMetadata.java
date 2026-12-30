package com.zangar.homeservices.media.domain;

import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.OptionalInt;
import java.util.Set;
import java.util.zip.CRC32;

/**
 * Removes location, device and other descriptive metadata from a JPEG, PNG or WebP without re-encoding: pixels and colour
 * profile are kept byte for byte, the EXIF orientation survives as the only tag, data after the end of the image is cut off.
 * Server-side twin of {@code packages/zangar_device/lib/src/image_metadata.dart}; keep the two in step.
 */
public final class ImageMetadata {
    private static final byte[] EXIF = "Exif\0\0".getBytes(StandardCharsets.US_ASCII);
    private static final Set<String> PNG_CHUNKS = Set.of("IHDR", "PLTE", "IDAT", "IEND", "tRNS", "cHRM", "gAMA", "iCCP",
            "sBIT", "sRGB", "cICP", "bKGD", "hIST", "pHYs", "sPLT", "acTL", "fcTL", "fdAT");
    private static final Set<String> WEBP_PICTURE = Set.of("VP8 ", "VP8L", "ANMF");
    private static final Set<String> WEBP_CHUNKS = Set.of("VP8 ", "VP8L", "VP8X", "ALPH", "ANIM", "ANMF", "ICCP");

    /** Far above any real photo; bounds the memory a file made of tiny blocks could take. */
    private static final int MAX_BLOCKS = 65_536;

    private ImageMetadata() {}

    private static void keep(List<Part> kept, Part block) {
        if (kept.size() >= MAX_BLOCKS) throw damaged();
        kept.add(block);
    }

    /** @throws IllegalArgumentException when the file is not one of the three formats or too damaged to be cleaned */
    public static byte[] strip(byte[] b) {
        if (ImageSniffer.matches("image/jpeg", b)) return jpeg(b);
        if (ImageSniffer.matches("image/png", b)) return png(b);
        if (ImageSniffer.matches("image/webp", b)) return webp(b);
        throw damaged();
    }

    private static IllegalArgumentException damaged() { return new IllegalArgumentException("damaged image"); }

    /** A slice of the source; nothing is copied until the result is assembled. */
    private record Part(byte[] source, int from, int length) {
        static Part of(byte[] bytes) { return new Part(bytes, 0, bytes.length); }
    }

    private static Part part(byte[] b, int from, long end) {
        if (end > b.length || end < from) throw damaged();
        return new Part(b, from, (int) end - from);
    }

    private static byte[] join(List<Part> parts) {
        byte[] out = new byte[parts.stream().mapToInt(Part::length).sum()];
        int at = 0;
        for (Part p : parts) {
            System.arraycopy(p.source(), p.from(), out, at, p.length());
            at += p.length();
        }
        return out;
    }

    private static boolean has(byte[] b, int at, int end, String expected) {
        if (at + expected.length() > end) return false;
        for (int i = 0; i < expected.length(); i++) if (b[at + i] != (byte) expected.charAt(i)) return false;
        return true;
    }

    private static String ascii(byte[] b, int at) { return new String(b, at, 4, StandardCharsets.US_ASCII); }

    // ---- EXIF orientation --------------------------------------------------------------------------------------------

    /** Orientation 2..8 of a TIFF block, with or without the "Exif" prefix; empty when absent, upright or unreadable. */
    private static OptionalInt orientation(byte[] b, int from, int end) {
        int start = has(b, from, end, "Exif\0\0") ? from + EXIF.length : from;
        if (end - start < 8) return OptionalInt.empty();
        ByteBuffer tiff = ByteBuffer.wrap(b, start, end - start).slice().order(b[start] == 0x49 ? ByteOrder.LITTLE_ENDIAN : ByteOrder.BIG_ENDIAN);
        long ifd = Integer.toUnsignedLong(tiff.getInt(4));
        if (ifd + 2 > tiff.limit()) return OptionalInt.empty();
        int count = Short.toUnsignedInt(tiff.getShort((int) ifd));
        for (int i = 0, at = (int) ifd + 2; i < count && at + 12 <= tiff.limit(); i++, at += 12) {
            if (tiff.getShort(at) != 0x0112) continue;
            int value = Short.toUnsignedInt(tiff.getShort(at + 8));
            return value >= 2 && value <= 8 ? OptionalInt.of(value) : OptionalInt.empty();
        }
        return OptionalInt.empty();
    }

    /** A TIFF block holding the orientation and nothing else. */
    private static byte[] orientationOnly(int value) {
        return new byte[] {0x4D, 0x4D, 0x00, 0x2A, 0, 0, 0, 8, // header, first directory at 8
                0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, (byte) value, 0, 0, // one SHORT entry
                0, 0, 0, 0}; // no further directory
    }

    // ---- JPEG --------------------------------------------------------------------------------------------------------

    private static byte[] jpeg(byte[] b) {
        List<Part> kept = new ArrayList<>();
        OptionalInt orientation = OptionalInt.empty();
        int at = 2;
        while (at + 1 < b.length) {
            int marker = b[at + 1] & 0xFF;
            if ((b[at] & 0xFF) != 0xFF || marker == 0xFF) {
                at++; // stray and fill bytes, ignored by decoders
                continue;
            }
            if (marker == 0xD9) break;
            Part segment = part(b, at, segmentEnd(b, at));
            int end = at + segment.length();
            if (marker == 0xE1 && orientation.isEmpty() && segment.length() > 4) orientation = orientation(b, at + 4, end);
            if (keepSegment(marker, b, at + 4, end)) keep(kept, segment);
            at = end;
            if (marker == 0xDA) {
                at = scanEnd(b, end);
                keep(kept, part(b, end, at));
            }
        }
        orientation.ifPresent(value -> addExifSegment(kept, value));
        kept.add(0, Part.of(new byte[] {(byte) 0xFF, (byte) 0xD8}));
        kept.add(Part.of(new byte[] {(byte) 0xFF, (byte) 0xD9}));
        return join(kept);
    }

    /** After the JFIF header when there is one, which must stay first. */
    private static void addExifSegment(List<Part> kept, int value) {
        var out = new ByteArrayOutputStream();
        out.writeBytes(new byte[] {(byte) 0xFF, (byte) 0xE1, 0, 34});
        out.writeBytes(EXIF);
        out.writeBytes(orientationOnly(value));
        boolean jfif = !kept.isEmpty() && (kept.getFirst().source()[kept.getFirst().from() + 1] & 0xFF) == 0xE0;
        kept.add(jfif ? 1 : 0, Part.of(out.toByteArray()));
    }

    private static long segmentEnd(byte[] b, int at) {
        int marker = b[at + 1] & 0xFF;
        if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) return at + 2L;
        if (at + 4 > b.length) throw damaged();
        int length = ((b[at + 2] & 0xFF) << 8) | (b[at + 3] & 0xFF);
        if (length < 2) throw damaged();
        return at + 2L + length;
    }

    /** Where the compressed data starting at {@code at} stops: the next real marker. */
    private static int scanEnd(byte[] b, int at) {
        for (int i = at; i + 1 < b.length; i++) {
            int next = b[i + 1] & 0xFF;
            if ((b[i] & 0xFF) == 0xFF && next != 0x00 && next != 0xFF && (next < 0xD0 || next > 0xD7)) return i;
        }
        return b.length;
    }

    /** Image structure, the JFIF header, the ICC profile and the Adobe colour transform stay. */
    private static boolean keepSegment(int marker, byte[] b, int body, int end) {
        if (marker == 0xFE) return false; // comment
        if (marker < 0xE0 || marker > 0xEF) return true;
        return switch (marker) {
            case 0xE0 -> has(b, body, end, "JFIF\0");
            case 0xE2 -> has(b, body, end, "ICC_PROFILE\0");
            case 0xEE -> has(b, body, end, "Adobe");
            default -> false;
        };
    }

    // ---- PNG ---------------------------------------------------------------------------------------------------------

    private static byte[] png(byte[] b) {
        List<Part> kept = new ArrayList<>();
        kept.add(part(b, 0, 8));
        OptionalInt orientation = OptionalInt.empty();
        int at = 8;
        String type = "";
        while (!"IEND".equals(type) && at + 8 <= b.length) {
            long length = Integer.toUnsignedLong(ByteBuffer.wrap(b).getInt(at));
            Part chunk = part(b, at, at + 12 + length);
            type = ascii(b, at + 4);
            if ("eXIf".equals(type) && orientation.isEmpty()) orientation = orientation(b, at + 8, at + 8 + (int) length);
            if (PNG_CHUNKS.contains(type)) keep(kept, chunk);
            at += chunk.length();
        }
        if (kept.size() > 1) orientation.ifPresent(value -> kept.add(2, exifChunk(value))); // right after IHDR
        return join(kept);
    }

    private static Part exifChunk(int value) {
        byte[] tiff = orientationOnly(value);
        ByteBuffer chunk = ByteBuffer.allocate(12 + tiff.length);
        chunk.putInt(tiff.length).put("eXIf".getBytes(StandardCharsets.US_ASCII)).put(tiff);
        CRC32 crc = new CRC32();
        crc.update(chunk.array(), 4, 4 + tiff.length);
        return Part.of(chunk.putInt((int) crc.getValue()).array());
    }

    // ---- WebP --------------------------------------------------------------------------------------------------------

    private static byte[] webp(byte[] b) {
        List<Part> kept = new ArrayList<>();
        OptionalInt orientation = OptionalInt.empty();
        int at = 12;
        // Bytes past the declared size are not part of the image and are cut off.
        int end = (int) Math.min(b.length, 8 + Integer.toUnsignedLong(ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN).getInt(4)));
        while (at + 8 <= end) {
            long length = Integer.toUnsignedLong(ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN).getInt(at + 4));
            long padded = at + 8 + length + (length & 1);
            Part chunk = part(b, at, padded == b.length + 1L ? b.length : padded);
            String type = ascii(b, at);
            if ("EXIF".equals(type) && orientation.isEmpty()) orientation = orientation(b, at + 8, at + 8 + (int) length);
            if (WEBP_CHUNKS.contains(type)) keep(kept, chunk);
            at += chunk.length();
        }
        if (kept.stream().noneMatch(part -> WEBP_PICTURE.contains(ascii(part.source(), part.from())))) {
            throw new IllegalArgumentException("damaged image");
        }
        rewriteWebpFlags(kept, orientation);
        int body = kept.stream().mapToInt(Part::length).sum();
        ByteBuffer header = ByteBuffer.allocate(12).order(ByteOrder.LITTLE_ENDIAN);
        header.put("RIFF".getBytes(StandardCharsets.US_ASCII)).putInt(body + 4).put("WEBP".getBytes(StandardCharsets.US_ASCII));
        kept.add(0, Part.of(header.array()));
        return join(kept);
    }

    /** Clears the EXIF and XMP flags of the extended header and adds the orientation back. */
    private static void rewriteWebpFlags(List<Part> chunks, OptionalInt orientation) {
        if (chunks.isEmpty() || chunks.getFirst().length() < 9 || !"VP8X".equals(ascii(chunks.getFirst().source(), chunks.getFirst().from()))) return;
        Part first = chunks.getFirst();
        byte[] header = join(List.of(first));
        header[8] &= ~0x0C;
        chunks.set(0, Part.of(header));
        orientation.ifPresent(value -> {
            header[8] |= 0x08;
            byte[] tiff = orientationOnly(value);
            ByteBuffer chunk = ByteBuffer.allocate(8 + tiff.length).order(ByteOrder.LITTLE_ENDIAN);
            chunk.put("EXIF".getBytes(StandardCharsets.US_ASCII)).putInt(tiff.length).put(tiff);
            chunks.add(Part.of(chunk.array()));
        });
    }
}
