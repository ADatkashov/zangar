package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

@SpringBootTest
class ContractDriftTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired
    @Qualifier("requestMappingHandlerMapping")
    RequestMappingHandlerMapping mapping;

    @Test
    void contractMatchesImplementedOperations() throws Exception {
        Set<String> implemented = new TreeSet<>();
        for (RequestMappingInfo info : mapping.getHandlerMethods().keySet()) {
            if (info.getPathPatternsCondition() == null) continue;
            for (var pattern : info.getPathPatternsCondition().getPatternValues()) {
                if (!pattern.startsWith("/api/v1/")) continue;
                for (var method : info.getMethodsCondition().getMethods()) {
                    implemented.add(method.name().toLowerCase() + " " + pattern);
                }
            }
        }

        Set<String> declared = new TreeSet<>();
        String path = null;
        Matcher pathLine = Pattern.compile("^  (/api/v1/\\S+):\\s*$").matcher("");
        Matcher methodLine = Pattern.compile("^    (get|post|put|delete|patch):\\s*$").matcher("");
        for (String line : Files.readAllLines(Path.of("api/openapi.yaml"))) {
            if (pathLine.reset(line).matches()) {
                path = pathLine.group(1);
            } else if (path != null && methodLine.reset(line).matches()) {
                declared.add(methodLine.group(1) + " " + path);
            }
        }

        assertThat(declared).as("contract vs implementation").isEqualTo(implemented);
        assertThat(implemented).hasSize(132);
    }
}
