package com.zangar.homeservices.marketing.application.control;

import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationDetail;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationList;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationView;
import com.zangar.homeservices.marketing.application.AutomationModels.Definition;
import com.zangar.homeservices.marketing.application.AutomationModels.FollowupTask;
import com.zangar.homeservices.marketing.application.AutomationModels.Preview;
import com.zangar.homeservices.marketing.application.AutomationModels.RunResult;
import com.zangar.homeservices.marketing.application.AutomationQueueService;
import com.zangar.homeservices.marketing.application.AutomationRunner;
import com.zangar.homeservices.marketing.application.AutomationService;

/** Audited automation changes made by Control. */
@Service
public class AutomationAdminService {
    private final AutomationService automations;
    private final AutomationQueueService queue;
    private final AutomationRunner runner;
    private final MarketingAuditService audit;

    AutomationAdminService(AutomationService automations, AutomationQueueService queue, AutomationRunner runner, MarketingAuditService audit) {
        this.automations = automations;
        this.queue = queue;
        this.runner = runner;
        this.audit = audit;
    }

    @Transactional
    public AutomationDetail create(Jwt actor, String name, Definition definition) {
        AutomationDetail d = automations.create(actor.getSubject(), name, definition);
        audit.record(actor, "marketing.automation.create", d.automation().id());
        return d;
    }

    @Transactional
    public AutomationDetail saveDraft(Jwt actor, UUID id, Definition definition) {
        AutomationDetail d = automations.saveDraft(actor.getSubject(), id, definition);
        audit.record(actor, "marketing.automation.draft", id);
        return d;
    }

    @Transactional
    public AutomationDetail publish(Jwt actor, UUID id) {
        AutomationDetail d = automations.publish(actor.getSubject(), id);
        audit.record(actor, "marketing.automation.publish", id);
        return d;
    }

    @Transactional
    public AutomationView enable(Jwt actor, UUID id) {
        AutomationView v = automations.enable(id);
        audit.record(actor, "marketing.automation.enable", id);
        return v;
    }

    @Transactional
    public AutomationView disable(Jwt actor, UUID id) {
        AutomationView v = automations.disable(id);
        audit.record(actor, "marketing.automation.disable", id);
        return v;
    }

    @Transactional
    public AutomationList emergencyStop(Jwt actor, boolean stop) {
        AutomationList l = automations.emergencyStop(actor.getSubject(), stop);
        audit.record(actor, stop ? "marketing.automation.stop_all" : "marketing.automation.resume_all", "all");
        return l;
    }

    @Transactional
    public Preview preview(Jwt actor, Definition definition) {
        Preview p = automations.preview(definition);
        audit.record(actor, "marketing.automation.preview", definition.trigger());
        return p;
    }

    @Transactional
    public Preview dryRun(Jwt actor, UUID id) {
        Preview p = automations.dryRun(id);
        audit.record(actor, "marketing.automation.dry_run", id);
        return p;
    }

    /** Not transactional: a run does provider I/O. The request is audited first. */
    public RunResult run(Jwt actor, UUID id) {
        audit.record(actor, "marketing.automation.run", id);
        return runner.run(actor.getSubject(), id);
    }

    @Transactional
    public void requeue(Jwt actor, UUID jobId) {
        queue.requeue(jobId);
        audit.record(actor, "marketing.automation.requeue", jobId);
    }

    @Transactional
    public FollowupTask closeTask(Jwt actor, UUID taskId, String status) {
        FollowupTask t = queue.close(actor.getSubject(), taskId, status);
        audit.record(actor, "marketing.automation.task_" + status, taskId);
        return t;
    }
}
