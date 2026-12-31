package com.zangar.aitower.governance.api.control;

import com.zangar.aitower.governance.application.GovernanceService;
import com.zangar.aitower.governance.domain.Approval;
import com.zangar.aitower.shared.Audit;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/control")
public class GovernanceControlController {
    record DecisionRequest(boolean approve, BigDecimal limitUsd, Long validMinutes, String note) {}

    record StopRequest(boolean on, String reason) {}

    private final GovernanceService governance;
    private final Audit audit;

    GovernanceControlController(GovernanceService governance, Audit audit) {
        this.governance = governance;
        this.audit = audit;
    }

    @GetMapping("/approvals")
    List<Approval> approvals() {
        return governance.list();
    }

    @PostMapping("/approvals/{id}")
    void decide(@PathVariable UUID id, @RequestBody DecisionRequest request) {
        governance.decide(id, request.approve(), request.limitUsd(),
                request.validMinutes() == null ? null : Duration.ofMinutes(request.validMinutes()), request.note());
    }

    @GetMapping("/emergency-stop")
    Map<String, Boolean> stopState() {
        return Map.of("on", governance.emergencyStop());
    }

    @PostMapping("/emergency-stop")
    void stop(@RequestBody StopRequest request) {
        governance.setEmergencyStop(request.on(), request.reason());
    }

    @GetMapping("/audit")
    List<Audit.Entry> audit(@RequestParam(defaultValue = "100") int limit) {
        return audit.latest(limit);
    }
}
