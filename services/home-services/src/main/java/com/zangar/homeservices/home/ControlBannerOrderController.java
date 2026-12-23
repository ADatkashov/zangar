package com.zangar.homeservices.home;

import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;
import java.util.HashSet;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Banner carousel order (slot 083): one call sets the whole order, so concurrent drags cannot interleave per banner. */
@RestController
@RequestMapping("/api/v1/control/banners")
class ControlBannerOrderController {
    record OrderBody(@NotEmpty @Size(max = 200) List<UUID> ids) {}

    private final JdbcClient jdbc;

    ControlBannerOrderController(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The listed banners get sort order 10, 20, 30 ... in the given sequence; banners not listed keep their value. */
    @PutMapping("/order")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    List<UUID> reorder(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody OrderBody body) {
        if (new HashSet<>(body.ids()).size() != body.ids().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "duplicate_banner", "A banner is listed twice");
        }
        long found = jdbc.sql("SELECT count(*) FROM (SELECT id FROM home_banner WHERE id IN (:ids) ORDER BY id FOR UPDATE) t")
                .param("ids", body.ids()).query(Long.class).single();
        if (found != body.ids().size()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "banner_not_found", "Banner not found");
        }
        int sort = 10;
        for (UUID id : body.ids()) {
            jdbc.sql("UPDATE home_banner SET sort_order = :s WHERE id = :id").param("s", sort).param("id", id).update();
            sort += 10;
        }
        ControlAudit.record(jdbc, actor, "banner.reorder", body.ids().get(0));
        return body.ids();
    }
}
