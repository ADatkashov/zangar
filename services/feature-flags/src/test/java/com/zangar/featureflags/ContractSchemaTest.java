package com.zangar.featureflags;

import static org.assertj.core.api.Assertions.assertThat;

import java.lang.reflect.ParameterizedType;
import java.lang.reflect.RecordComponent;
import java.lang.reflect.Type;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import org.yaml.snakeyaml.Yaml;

/**
 * DTOs are written from the contract, so every response and request schema must have exactly the fields and
 * JSON types of the Java record the handler uses, and every query parameter must be declared.
 */
@SpringBootTest
class ContractSchemaTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired
    @Qualifier("requestMappingHandlerMapping")
    RequestMappingHandlerMapping mapping;

    private Map<String, Object> schemas;
    private final List<String> offenders = new ArrayList<>();

    @Test
    void schemasMatchTheImplementation() throws Exception {
        Map<String, Object> contract = new Yaml().load(Files.readString(Path.of("api/openapi.yaml")));
        schemas = map(map(contract.get("components")).get("schemas"));
        Map<String, Object> paths = map(contract.get("paths"));
        for (var entry : mapping.getHandlerMethods().entrySet()) {
            RequestMappingInfo info = entry.getKey();
            if (info.getPathPatternsCondition() == null) continue;
            for (String path : info.getPathPatternsCondition().getPatternValues()) {
                if (!path.startsWith("/api/v1/")) continue;
                for (var method : info.getMethodsCondition().getMethods()) {
                    var operation = map(map(paths.get(path)).get(method.name().toLowerCase()));
                    check(method.name() + " " + path, operation, entry.getValue().getMethodParameters(),
                            entry.getValue().getMethod().getGenericReturnType());
                }
            }
        }
        assertThat(offenders).isEmpty();
    }

    private void check(String where, Map<String, Object> operation,
                       org.springframework.core.MethodParameter[] parameters, Type returned) {
        Type type = returned instanceof ParameterizedType p && p.getRawType() == ResponseEntity.class
                ? p.getActualTypeArguments()[0] : returned;
        var responses = map(operation.get("responses"));
        var success = responses.entrySet().stream().filter(e -> String.valueOf(e.getKey()).startsWith("2")).findFirst();
        if (success.isEmpty()) {
            offenders.add(where + " declares no success response");
            return;
        }
        Object content = map(success.get().getValue()).get("content");
        boolean empty = type == void.class || type == Void.class;
        if (empty != (content == null)) offenders.add(where + " response body presence differs");
        else if (!empty) compare(where + " response", schemaOf(content), type);

        Set<String> declared = new LinkedHashSet<>();
        if (operation.get("parameters") instanceof List<?> list) {
            list.forEach(p -> {
                if ("query".equals(map(p).get("in"))) declared.add((String) map(p).get("name"));
            });
        }
        Set<String> implemented = new LinkedHashSet<>();
        boolean body = false;
        for (var parameter : parameters) {
            if (parameter.hasParameterAnnotation(RequestParam.class)) implemented.add(parameter.getParameter().getName());
            if (parameter.hasParameterAnnotation(RequestBody.class)) {
                body = true;
                if (operation.get("requestBody") == null) offenders.add(where + " declares no request body");
                else compare(where + " request", schemaOf(map(operation.get("requestBody")).get("content")),
                        parameter.getGenericParameterType());
            }
        }
        if (!body && operation.get("requestBody") != null) offenders.add(where + " declares a body it does not read");
        if (!declared.equals(implemented)) offenders.add(where + " query parameters " + declared + " vs " + implemented);
    }

    private static Object schemaOf(Object content) {
        return map(map(content).get("application/json")).get("schema");
    }

    private void compare(String where, Object schema, Type type) {
        Map<String, Object> s = map(schema);
        if (s.get("$ref") instanceof String ref) s = map(schemas.get(ref.substring(ref.lastIndexOf('/') + 1)));
        Type raw = type instanceof ParameterizedType p ? p.getRawType() : type;
        String expected = jsonType(raw);
        Object actual = s.get("type") instanceof List<?> union ? union.getFirst() : s.get("type");
        if (!expected.equals(actual)) {
            offenders.add(where + " is " + actual + ", implementation is " + expected);
        } else if (List.class.isAssignableFrom((Class<?>) raw)) {
            compare(where + "[]", s.get("items"), ((ParameterizedType) type).getActualTypeArguments()[0]);
        } else if (((Class<?>) raw).isRecord()) {
            Map<String, Object> properties = map(s.get("properties"));
            Set<String> fields = new LinkedHashSet<>();
            for (RecordComponent component : ((Class<?>) raw).getRecordComponents()) {
                fields.add(component.getName());
                if (properties.containsKey(component.getName())) {
                    compare(where + "." + component.getName(), properties.get(component.getName()),
                            component.getGenericType());
                }
            }
            if (!fields.equals(properties.keySet())) {
                offenders.add(where + " fields " + properties.keySet() + " vs " + ((Class<?>) raw).getSimpleName() + " " + fields);
            }
        }
    }

    private static String jsonType(Type raw) {
        if (raw == String.class || raw == java.util.UUID.class || raw == java.time.OffsetDateTime.class
                || raw == java.time.LocalDate.class || raw == java.time.LocalTime.class) return "string";
        if (raw == int.class || raw == Integer.class || raw == long.class || raw == Long.class) return "integer";
        if (raw == java.math.BigDecimal.class) return "number";
        if (raw == boolean.class || raw == Boolean.class) return "boolean";
        if (raw instanceof Class<?> c && List.class.isAssignableFrom(c)) return "array";
        return "object";
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> map(Object value) {
        return value == null ? Map.of() : (Map<String, Object>) value;
    }
}
