package com.zangar.beauty.partner.application;

import com.zangar.beauty.media.application.ImageSpec;
import com.zangar.beauty.media.application.ImageUpload;
import com.zangar.beauty.media.application.ImageUploadService;
import com.zangar.beauty.partner.infrastructure.PartnerRepository;
import com.zangar.beauty.partner.infrastructure.SpecialistRepository;
import com.zangar.beauty.security.TenantAccess;
import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** Specialist photos and the salon logo. */
@Service
public class BusinessPartnerMediaService {
    private final PartnerRepository partners;
    private final SpecialistRepository specialists;
    private final ImageUploadService uploads;
    private final TenantAccess tenants;
    private final TransactionTemplate tx;

    public BusinessPartnerMediaService(PartnerRepository partners, SpecialistRepository specialists, ImageUploadService uploads, TenantAccess tenants,
                                       PlatformTransactionManager transactions) {
        this.partners = partners;
        this.specialists = specialists;
        this.uploads = uploads;
        this.tenants = tenants;
        this.tx = new TransactionTemplate(transactions);
    }

    public ImageUpload prepareSpecialistPhoto(Jwt jwt, UUID specialistId, ImageSpec spec) {
        requireOwnSpecialist(jwt, specialistId);
        return uploads.prepare("catalog/specialists/" + specialistId, spec);
    }

    /** Both confirmations copy the image before the transaction and check the tenant again inside it. */
    public void confirmSpecialistPhoto(Jwt jwt, UUID specialistId, ImageSpec spec) {
        requireOwnSpecialist(jwt, specialistId);
        String key = uploads.confirm("catalog/specialists/" + specialistId, spec);
        tx.executeWithoutResult(status -> {
            requireOwnSpecialist(jwt, specialistId);
            specialists.setPhoto(specialistId, key);
        });
    }

    public ImageUpload prepareLogo(Jwt jwt, ImageSpec spec) {
        return uploads.prepare("catalog/partners/" + tenants.partnerOf(jwt).id(), spec);
    }

    public void confirmLogo(Jwt jwt, ImageSpec spec) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        String key = uploads.confirm("catalog/partners/" + partnerId, spec);
        tx.executeWithoutResult(status -> partners.setLogo(tenants.partnerOf(jwt).id(), key));
    }

    private void requireOwnSpecialist(Jwt jwt, UUID specialistId) {
        if (!tenants.ownSpecialist(tenants.partnerOf(jwt).id(), specialistId)) {
            throw BusinessSpecialistService.notFound();
        }
    }
}
