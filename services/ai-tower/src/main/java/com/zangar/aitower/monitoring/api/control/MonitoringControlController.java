package com.zangar.aitower.monitoring.api.control;

import com.zangar.aitower.monitoring.application.MonitoringService;
import com.zangar.aitower.monitoring.domain.Observation;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/control")
public class MonitoringControlController {
    record Report(String source, String kind, List<Observation> items) {}

    private final MonitoringService monitoring;

    MonitoringControlController(MonitoringService monitoring) {
        this.monitoring = monitoring;
    }

    @GetMapping("/overview")
    MonitoringService.Overview overview() {
        return monitoring.overview();
    }

    @GetMapping("/observations")
    List<Observation> observations() {
        return monitoring.observations();
    }

    @PostMapping("/observations")
    void report(@RequestBody Report request) {
        monitoring.report(request.source(), request.kind(), request.items());
    }
}
