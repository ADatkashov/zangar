package com.zangar.beauty.operators.domain;

import java.util.List;

/** bootstrapSubjects: deployment-configured super admins that exist without a row; they are not editable here. */
public record OperatorPage(long total, List<OperatorView> items, boolean hasNext, List<String> bootstrapSubjects) {}
