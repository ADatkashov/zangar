package com.zangar.homeservices.media.domain;

import java.nio.charset.StandardCharsets;
import org.junit.jupiter.api.Test;
import static com.zangar.homeservices.media.SyntheticImages.*;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class ImageMetadataTest {
    private static String text(byte[] b) { return new String(b, StandardCharsets.ISO_8859_1); }

    @Test void jpegKeepsPixelsProfileAndOrientationOnly() {
        byte[] out = ImageMetadata.strip(jpeg(6));
        assertThat(text(out)).doesNotContain(SECRET).contains("JFIF", "ICC_PROFILE", "icc-data", "Exif", "\u0011ÿ\u0000\"ÿÐ3");
        assertThat(out).endsWith(bytes(0x33, 0xFF, 0xD9));
        assertThat(text(out).indexOf("JFIF")).isLessThan(text(out).indexOf("Exif"));
        assertThat(text(out)).contains(text(bytes("Exif\0\0MM\0*", 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6)));
        assertThat(ImageMetadata.strip(out)).isEqualTo(out);
        assertThat(text(ImageMetadata.strip(jpeg(1)))).doesNotContain("Exif");
    }

    @Test void pngKeepsImageChunksAndOrientation() {
        byte[] out = ImageMetadata.strip(png(8));
        assertThat(text(out)).doesNotContain(SECRET, "tEXt").contains("IHDR", "iCCP", "eXIf", "IDATpixels", "IEND");
        assertThat(ImageMetadata.strip(out)).isEqualTo(out);
        assertThat(text(ImageMetadata.strip(png(1)))).doesNotContain("eXIf");
    }

    @Test void webpKeepsImageChunksAndOrientationAndFixesFlags() {
        byte[] out = ImageMetadata.strip(webp(3));
        assertThat(text(out)).doesNotContain(SECRET, "XMP ").contains("ICCP", "VP8 ", "EXIF");
        assertThat(out[20]).as("ICC and EXIF flags stay, XMP is cleared").isEqualTo((byte) 0x28);
        assertThat(out[4] & 0xFF).isEqualTo(out.length - 8);
        assertThat(ImageMetadata.strip(out)).isEqualTo(out);
        assertThat(ImageMetadata.strip(webp(1))[20]).isEqualTo((byte) 0x20);
    }

    @Test void webpIgnoresBytesAfterTheDeclaredSize() {
        byte[] image = webp(3);
        byte[] padded = java.util.Arrays.copyOf(image, image.length + 12);
        java.util.Arrays.fill(padded, image.length, padded.length, (byte) 0x7F);
        assertThat(ImageMetadata.strip(padded)).isEqualTo(ImageMetadata.strip(image));
    }

    @Test void damagedAndForeignFilesAreRefused() {
        for (byte[] bad : new byte[][] {bytes("not an image"), bytes(0xFF, 0xD8, 0xFF, 0xE1, 0x7F, 0),
                bytes(0x89, "PNG\r\n", 0x1A, "\n", 0xFF, 0xFF, 0xFF, 0xF0, "IDATx"),
                bytes("RIFF", 9, 0, 0, 0, "WEBPVP8 ", 0xFF, 0xFF, 0xFF, 0xFF)}) {
            assertThatThrownBy(() -> ImageMetadata.strip(bad)).isInstanceOf(IllegalArgumentException.class);
        }
    }
}
