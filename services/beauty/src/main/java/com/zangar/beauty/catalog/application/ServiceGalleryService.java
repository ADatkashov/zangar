package com.zangar.beauty.catalog.application;

import com.zangar.beauty.catalog.domain.GalleryView;
import com.zangar.beauty.catalog.infrastructure.ServiceGalleryRepository;
import com.zangar.beauty.catalog.infrastructure.ServiceOfferRepository;
import com.zangar.beauty.media.application.ImageSpec;
import com.zangar.beauty.media.application.ImageUpload;
import com.zangar.beauty.media.application.ImageUploadService;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** Business management of a service offer's gallery. */
@Service
public class ServiceGalleryService {
    private final ServiceOfferRepository offers;
    private final ServiceGalleryRepository gallery;
    private final ImageUploadService uploads;
    private final TenantAccess tenants;
    private final TransactionTemplate tx;

    public ServiceGalleryService(ServiceOfferRepository offers, ServiceGalleryRepository gallery,
                                 ImageUploadService uploads, TenantAccess tenants,
                                 PlatformTransactionManager transactions) {
        this.offers = offers;
        this.gallery = gallery;
        this.uploads = uploads;
        this.tenants = tenants;
        this.tx = new TransactionTemplate(transactions);
    }

    public ImageUpload prepareUpload(Jwt jwt, UUID serviceId, ImageSpec spec) {
        requireOwnService(jwt, serviceId);
        return uploads.prepare("catalog/services/" + serviceId, spec);
    }

    @Transactional(readOnly = true)
    public List<GalleryView> list(Jwt jwt, UUID serviceId) {
        requireOwnService(jwt, serviceId);
        return gallery.list(serviceId);
    }

    /** The image is copied before the transaction, so no pooled connection waits on storage. */
    public void confirm(Jwt jwt, UUID serviceId, ImageSpec spec) {
        requireOwnService(jwt, serviceId);
        String key = uploads.confirm("catalog/services/" + serviceId, spec);
        tx.executeWithoutResult(status -> {
            requireOwnService(jwt, serviceId);
            gallery.append(serviceId, key, spec.revision());
        });
    }

    @Transactional
    public void remove(Jwt jwt, UUID serviceId, UUID imageId) {
        requireOwnService(jwt, serviceId);
        if (gallery.hide(serviceId, imageId) == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "gallery_image_not_found", "Gallery image not found");
        }
    }

    private void requireOwnService(Jwt jwt, UUID serviceId) {
        if (!offers.owns(tenants.partnerOf(jwt).id(), serviceId)) {
            throw ServiceOfferService.serviceNotFound();
        }
    }
}
