package com.zangar.homeservices.media.application;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.media.InMemoryPhotoStorage;
import com.zangar.homeservices.web.ApiException;
import org.junit.jupiter.api.Test;
import static com.zangar.homeservices.media.SyntheticImages.*;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SealedUploadsTest {
    private final InMemoryPhotoStorage storage = new InMemoryPhotoStorage();
    private final SealedUploads uploads = new SealedUploads(storage);

    @Test void sealsUnderAnotherKeyAndRepeatingFindsTheSameObject() {
        byte[] original = jpeg(6);
        storage.objects.put("a/1", original);
        String key = uploads.seal("a/1", "image/jpeg", original.length);
        assertThat(key).isEqualTo("a/1.clean");
        assertThat(storage.objects).containsOnlyKeys(key);
        assertThat(new String(storage.objects.get(key), java.nio.charset.StandardCharsets.ISO_8859_1)).doesNotContain(SECRET);
        assertThat(uploads.seal("a/1", "image/jpeg", original.length)).isEqualTo(key);
    }

    @Test void nothingUploadedOrWrongSizeIsNotConfirmed() {
        assertThat(uploads.seal("a/1", "image/jpeg", 10)).isNull();
        storage.objects.put("a/1", jpeg(6));
        assertThat(uploads.seal("a/1", "image/jpeg", 10)).isNull();
        assertThat(storage.objects).containsOnlyKeys("a/1");
    }

    @Test void removingAPhotoRemovesBothObjectsOfThePair() {
        for (String recorded : new String[] {"a/1", "a/1.clean"}) {
            var objects = new java.util.HashSet<>(java.util.Set.of("a/1", "a/1.clean", "a/2"));
            PhotoStorage storage = new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) { return null; }
                @Override public boolean exists(String key, long sizeBytes) { return objects.contains(key); }
                @Override public void deleteImage(String key) { objects.remove(key); }
            };
            storage.deletePhoto(recorded);
            assertThat(objects).containsExactly("a/2");
        }
    }

    @Test void theOriginalSurvivesAFailedWriteAndADamagedFile() {
        byte[] original = png(1);
        storage.objects.put("a/1", original);
        storage.failPut = true;
        assertThatThrownBy(() -> uploads.seal("a/1", "image/png", original.length)).isInstanceOf(IllegalStateException.class);
        assertThat(storage.objects).containsOnlyKeys("a/1");
        storage.failPut = false;
        for (int i = 0; i < 3; i++) { // a refused file never leaves a slot taken
            byte[] damaged = bytes(0xFF, 0xD8, 0xFF, 0xE1, 0x7F, 0);
            storage.objects.put("a/2", damaged);
            assertThatThrownBy(() -> uploads.seal("a/2", "image/jpeg", damaged.length)).isInstanceOf(ApiException.class);
        }
        assertThat(uploads.seal("a/1", "image/png", original.length)).isEqualTo("a/1.clean");
    }
}
