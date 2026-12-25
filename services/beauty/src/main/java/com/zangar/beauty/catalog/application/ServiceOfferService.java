package com.zangar.beauty.catalog.application;

import com.zangar.beauty.catalog.domain.ServiceView;
import com.zangar.beauty.catalog.domain.ServiceWrite;
import com.zangar.beauty.catalog.infrastructure.ServiceOfferRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Business management of the salon's own service offers. */
@Service
public class ServiceOfferService {
    private final ServiceOfferRepository offers;
    private final TenantAccess tenants;

    public ServiceOfferService(ServiceOfferRepository offers, TenantAccess tenants) {
        this.offers = offers;
        this.tenants = tenants;
    }

    @Transactional(readOnly = true)
    public List<ServiceView> services(Jwt jwt) {
        return offers.listOwn(tenants.partnerOf(jwt).id());
    }

    @Transactional
    public ServiceView create(Jwt jwt, ServiceWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        requireActiveCategory(body.categoryId());
        UUID id = UUID.randomUUID();
        offers.insert(id, partner.id(), partner.city(), body);
        return ownService(partner.id(), id);
    }

    @Transactional
    public ServiceView update(Jwt jwt, UUID id, ServiceWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        requireActiveCategory(body.categoryId());
        if (offers.update(partner.id(), id, body) == 0) {
            throw serviceNotFound();
        }
        return ownService(partner.id(), id);
    }

    private void requireActiveCategory(UUID categoryId) {
        if (categoryId != null && !offers.activeCategoryExists(categoryId)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "category_not_found", "Category not found");
        }
    }

    private ServiceView ownService(UUID partnerId, UUID serviceId) {
        return offers.findOwn(partnerId, serviceId).orElseThrow(ServiceOfferService::serviceNotFound);
    }

    static ApiException serviceNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
    }
}
