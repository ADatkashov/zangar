package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.homeservices.media.domain.ImageMetadata;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Base64;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;

/** The DEV smoke uploads a photo and expects the same bytes back, so its file must survive metadata cleaning unchanged. */
class DevSmokePhotoTest {
    @Test
    void thePhotoTheDevSmokeUploadsIsServedUnchanged() throws IOException {
        String script = Files.readString(Path.of("ops", "dev_smoke.py"));
        var constant = Pattern.compile("TINY_JPEG = base64\\.b64decode\\(([^)]*)\\)").matcher(script);
        assertThat(constant.find()).isTrue();
        byte[] photo = Base64.getDecoder().decode(constant.group(1).replaceAll("[\"\\s]", ""));

        assertThat(ImageMetadata.strip(photo)).isEqualTo(photo);
    }
}
