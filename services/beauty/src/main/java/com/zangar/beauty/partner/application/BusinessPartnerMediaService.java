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
import org.springframework.transaction.annotation.Transactional;

/** Specialist photos and the salon logo. */
@Service
public class BusinessPartnerMediaService {
    private final PartnerRepository partners;
    private final SpecialistRepository specialists;
    private final ImageUploadService uploads;
    private final TenantAccess tenants;

    public BusinessPartnerMediaService(PartnerRepository partners, SpecialistRepository specialists, ImageUploadService uploads, TenantAccess tenants) {
        this.partners = partners;
        this.specialists = specialists;
        this.uploads = uploads;
        this.tenants = tenants;
    }

    public ImageUpload prepareSpecialistPhoto(Jwt jwt, UUID specialistId, ImageSpec spec) {
        requireOwnSpecialist(jwt, specialistId);
        return uploads.prepare("catalog/specialists/" + specialistId, spec);
    }

    @Transactional
    public void confirmSpecialistPhoto(Jwt jwt, UUID specialistId, ImageSpec spec) {
        requireOwnSpecialist(jwt, specialistId);
        specialists.setPhoto(specialistId, uploads.confirm("catalog/specialists/" + specialistId, spec));
    }

    public ImageUpload prepareLogo(Jwt jwt, ImageSpec spec) {
        return uploads.prepare("catalog/partners/" + tenants.partnerOf(jwt).id(), spec);
    }

    @Transactional
    public void confirmLogo(Jwt jwt, ImageSpec spec) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        partners.setLogo(partnerId, uploads.confirm("catalog/partners/" + partnerId, spec));
    }

    private void requireOwnSpecialist(Jwt jwt, UUID specialistId) {
        if (!tenants.ownSpecialist(tenants.partnerOf(jwt).id(), specialistId)) {
            throw BusinessSpecialistService.notFound();
        }
    }
}
