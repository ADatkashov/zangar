package com.zangar.homeservices.media;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** Object storage with content access, kept in memory. */
public class InMemoryPhotoStorage implements PhotoStorage {
    public final Map<String, byte[]> objects = new ConcurrentHashMap<>();
    public volatile boolean failPut;
    /** Object content is remote and slow in real storage, so no test may reach it while a transaction holds a connection. */
    private static void outsideTransaction() {
        if (TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new IllegalStateException("storage called inside a database transaction");
        }
    }
    /** Whether a database transaction was open when an image was last written. */
    public volatile boolean wroteInTransaction;

    @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
        return new UploadTarget("https://storage.test/" + key, Instant.parse("2030-01-01T00:00:00Z"));
    }
    @Override public UploadTarget viewUrl(String key) {
        return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z"));
    }
    @Override public void putImage(String key, String contentType, byte[] bytes) {
        wroteInTransaction = TransactionSynchronizationManager.isActualTransactionActive();
        outsideTransaction();
        if (failPut) throw new IllegalStateException("storage down");
        objects.put(key, bytes);
    }
    @Override public void deleteImage(String key) { objects.remove(key); }
    @Override public boolean contentAccess() { return true; }
    @Override public byte[] readImage(String key, long sizeBytes) { return exists(key, sizeBytes) ? objects.get(key) : null; }
    @Override public boolean holds(String key) { outsideTransaction(); return objects.containsKey(key); }
    @Override public boolean exists(String key, long sizeBytes) { outsideTransaction(); return objects.containsKey(key) && objects.get(key).length == sizeBytes; }
}
