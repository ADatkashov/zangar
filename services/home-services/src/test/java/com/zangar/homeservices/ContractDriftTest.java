package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

/** The committed contract (api/openapi.yaml) must list exactly the HTTP operations the service implements. */
@SpringBootTest
class ContractDriftTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired @org.springframework.beans.factory.annotation.Qualifier("requestMappingHandlerMapping") RequestMappingHandlerMapping mapping;

    @Test void controlCityInputDoesNotShadowProfileCity() throws Exception {
        var lines = Files.readAllLines(Path.of("api/openapi.yaml"));
        for (String name : new String[]{"CityInput", "ControlCityInput"}) {
            assertThat(lines.stream().filter(l -> l.equals("    " + name + ":")).count()).isEqualTo(1);
        }
        String yaml = String.join("\n", lines);
        assertThat(yaml.substring(yaml.indexOf("operationId: controlUpdateCity")).split("responses:", 2)[0])
                .contains("/schemas/ControlCityInput");
        assertThat(yaml.substring(yaml.indexOf("operationId: putMyCity")).split("responses:", 2)[0])
                .contains("/schemas/CityInput");
    }

    @Test void contractMatchesImplementedOperations() throws Exception {
        Set<String> implemented = new TreeSet<>();
        for (RequestMappingInfo info : mapping.getHandlerMethods().keySet()) {
            if (info.getPathPatternsCondition() == null) continue;
            for (var p : info.getPathPatternsCondition().getPatternValues()) {
                if (!p.startsWith("/api/v1/")) continue;
                for (var m : info.getMethodsCondition().getMethods()) implemented.add(m.name().toLowerCase() + " " + p);
            }
        }
        Set<String> declared = new TreeSet<>();
        String path = null;
        Matcher pathLine = Pattern.compile("^  (/api/v1/\\S+):\\s*$").matcher("");
        Matcher methodLine = Pattern.compile("^    (get|post|put|delete|patch):\\s*$").matcher("");
        for (String line : Files.readAllLines(Path.of("api/openapi.yaml"))) {
            if (pathLine.reset(line).matches()) path = pathLine.group(1);
            else if (path != null && methodLine.reset(line).matches()) declared.add(methodLine.group(1) + " " + path);
        }
        assertThat(declared).as("contract vs implementation").isEqualTo(implemented);
<<<<<<< HEAD
        assertThat(implemented).hasSize(362);
=======
        assertThat(implemented).hasSize(366);
>>>>>>> origin/main
    }
}
