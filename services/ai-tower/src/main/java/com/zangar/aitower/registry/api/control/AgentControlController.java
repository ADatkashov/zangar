package com.zangar.aitower.registry.api.control;

import com.zangar.aitower.registry.application.RegistryService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import java.util.List;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/control")
public class AgentControlController {
    record RunnerRequest(@Pattern(regexp = "[a-z0-9][a-z0-9-]{1,62}") String name, @NotEmpty List<String> agentIds) {}

    private final RegistryService registry;

    AgentControlController(RegistryService registry) {
        this.registry = registry;
    }

    @GetMapping("/agents")
    List<RegistryService.AgentView> agents() {
        return registry.views();
    }

    @GetMapping("/agents/{id}")
    RegistryService.AgentView agent(@PathVariable String id) {
        return registry.view(id);
    }

    @PostMapping("/agents/{id}/pause")
    void pause(@PathVariable String id) {
        registry.setPaused(id, true);
    }

    @PostMapping("/agents/{id}/resume")
    void resume(@PathVariable String id) {
        registry.setPaused(id, false);
    }

    @PostMapping("/runners")
    RegistryService.IssuedRunner issue(@Valid @RequestBody RunnerRequest request) {
        return registry.issueRunner(request.name(), request.agentIds());
    }

    @DeleteMapping("/runners/{name}")
    void revoke(@PathVariable String name) {
        registry.revokeRunner(name);
    }
}
