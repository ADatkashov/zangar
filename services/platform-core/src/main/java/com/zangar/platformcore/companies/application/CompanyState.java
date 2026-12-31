package com.zangar.platformcore.companies.application;

import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.StateStreams;
import com.zangar.platformcore.companies.domain.Company;
import com.zangar.platformcore.companies.domain.Profile;
import com.zangar.platformcore.companies.infrastructure.CompanyRepository;
import com.zangar.platformcore.web.Checksum;
import java.util.List;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

/**
 * Recomputes a company from its profiles and publishes it when what consumers see has changed. The published state is
 * identity only: no members and no business data of any domain. Call inside the transaction, under the module lock.
 */
@Component
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyState {
    static final String STREAM = "companies";
    static final String STATE_TYPE = "companies.company.state";
    private final CompanyRepository companies;
    private final StateStreams streams;

    CompanyState(CompanyRepository companies, StateStreams streams) {
        this.companies = companies;
        this.streams = streams;
    }

    void refresh(UUID companyId) {
        Company company = companies.find(companyId).orElseThrow();
        List<Profile> profiles = companies.profilesOf(companyId);
        Company.Status status = company.status(profiles);
        List<Profile> live = profiles.stream().filter(p -> p.state() == Profile.State.LIVE).toList();
        String name = name(company, live);
        UUID mergedInto = live.isEmpty() ? company.mergedInto() : null;
        boolean gone = status == Company.Status.ERASED || status == Company.Status.WITHDRAWN;
        ObjectNode payload = gone ? null : payload(status, name, mergedInto, live);
        String published = gone ? status.name() : Checksum.sha256(payload.toString());
        if (published.equals(company.published()) && java.util.Objects.equals(name, company.name())
                && java.util.Objects.equals(mergedInto, company.mergedInto())) {
            return;
        }
        companies.save(new Company(companyId, name, company.nameOverridden() && !live.isEmpty(),
                company.deactivated(), mergedInto, published, company.version() + 1));
        if (published.equals(company.published())) {
            return;
        }
        if (gone) {
            streams.erase(STREAM, STATE_TYPE, "company", companyId.toString());
        } else {
            streams.publish(StateStreams.State.of(STREAM, STATE_TYPE, "company", companyId.toString(), payload));
        }
    }

    /** The operator's name, else the name of the profile the company was created for, else of another profile. */
    private static String name(Company company, List<Profile> live) {
        if (live.isEmpty()) {
            return null;
        }
        if (company.nameOverridden()) {
            return company.name();
        }
        return live.stream().filter(p -> p.originCompanyId().equals(company.id())).findFirst()
                .orElse(live.getFirst()).data().name();
    }

    private static ObjectNode payload(Company.Status status, String name, UUID mergedInto, List<Profile> live) {
        ObjectNode payload = Json.MAPPER.createObjectNode().put("status", status.name());
        if (name != null) {
            payload.put("name", name);
        }
        if (mergedInto != null) {
            payload.put("mergedInto", mergedInto.toString());
        }
        ArrayNode profiles = payload.putArray("profiles");
        live.forEach(p -> profiles.addObject().put("domain", p.domain()).put("profileId", p.profileId().toString()));
        return payload;
    }
}
