package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.analytics.application.TemplateModels.Params;
import com.zangar.homeservices.analytics.application.TemplateModels.Template;
import com.zangar.homeservices.analytics.domain.ReportFilter;
import com.zangar.homeservices.analytics.infrastructure.ReportTemplateRepository;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Saved report parameters (slot 096 "Шаблоны"). Only filters are stored; the period is chosen when the template is used. */
@Service
public class ReportTemplateService {
    static final int MAX_TEMPLATES = 50;

    private final ReportTemplateRepository repository;

    ReportTemplateService(ReportTemplateRepository repository) {
        this.repository = repository;
    }

    public List<Template> list() {
        return repository.list();
    }

    @Transactional
    public Template create(Jwt actor, String name, String type, Params params) {
        String n = name == null ? "" : name.strip();
        if (n.isEmpty() || n.length() > 80) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_name", "Template name must be 1 to 80 characters");
        // The same validation as a real report run; a dummy period satisfies the period rule.
        OffsetDateTime now = OffsetDateTime.now();
        ReportFilter checked = ReportFilter.of(type, now.minusDays(1), now, params.group(), params.city(), params.categoryId(), params.partnerId(),
                params.statuses(), Boolean.TRUE.equals(params.paidOnly()));
        Params clean = new Params(checked.group(), checked.city(), checked.categoryId(), checked.partnerId(), checked.statuses(), checked.paidOnly());
        long count = repository.count();
        if (count >= MAX_TEMPLATES) throw new ApiException(HttpStatus.CONFLICT, "template_limit", "Too many report templates");
        UUID id = UUID.randomUUID();
        try {
            repository.insert(id, n, checked.type(), clean, actor.getSubject());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "template_exists", "A template with this name already exists");
        }
        repository.audit(actor, "analytics.template.create", id);
        return new Template(id, n, checked.type(), clean, OffsetDateTime.now().toString());
    }

    @Transactional
    public void delete(Jwt actor, UUID id) {
        if (repository.delete(id) == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "template_not_found", "Report template not found");
        }
        repository.audit(actor, "analytics.template.delete", id);
    }
}
