package com.zangar.beauty.operators.application;

import com.zangar.beauty.operators.domain.AuditEntry;
import com.zangar.beauty.operators.domain.AuditFilter;
import com.zangar.beauty.operators.infrastructure.AuditLogRepository;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read side of the audit log, newest first. */
@Service
public class AuditLogService {
    private final AuditLogRepository log;

    AuditLogService(AuditLogRepository log) {
        this.log = log;
    }

    @Transactional(readOnly = true)
    public PageResult<AuditEntry> page(AuditFilter filter, PageQuery page) {
        return page.result(log.count(filter), log.page(filter, page.size(), page.offset()));
    }
}
