package com.zangar.homeservices.marketing.infrastructure;

import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** One row per campaign and network, claimed before the network is called so a campaign is never created twice. */
@Repository
public class ProviderCampaignRepository {
    public record Link(String status, String externalRef) {}

    private final JdbcClient jdbc;

    ProviderCampaignRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** True when the caller now owns the creation: there was no row, or the last attempt certainly failed. */
    public boolean claim(String provider, UUID campaignId, String actor) {
        return jdbc.sql("""
                INSERT INTO mkt_provider_campaign (provider, campaign_id, status, created_by) VALUES (:p, :c, 'creating', :a)
                ON CONFLICT (provider, campaign_id) DO UPDATE SET status = 'creating', created_by = :a, updated_at = current_timestamp
                    WHERE mkt_provider_campaign.status = 'failed'""")
                .param("p", provider).param("c", campaignId).param("a", actor).update() == 1;
    }

    public Optional<Link> find(String provider, UUID campaignId) {
        return jdbc.sql("SELECT status, external_ref FROM mkt_provider_campaign WHERE provider = :p AND campaign_id = :c")
                .param("p", provider).param("c", campaignId)
                .query((rs, n) -> new Link(rs.getString("status"), rs.getString("external_ref"))).optional();
    }

    public void finish(String provider, UUID campaignId, String status, String externalRef) {
        jdbc.sql("UPDATE mkt_provider_campaign SET status = :s, external_ref = :r, updated_at = current_timestamp "
                        + "WHERE provider = :p AND campaign_id = :c")
                .param("s", status).param("r", externalRef, java.sql.Types.VARCHAR).param("p", provider).param("c", campaignId).update();
    }
}
