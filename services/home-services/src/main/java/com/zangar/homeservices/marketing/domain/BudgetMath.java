package com.zangar.homeservices.marketing.domain;

import java.time.LocalDate;
import java.time.YearMonth;

/** Plan-versus-actual arithmetic in integer tenge: usage, alert thresholds and the linear month-end forecast. */
public final class BudgetMath {
    private BudgetMath() {}

    public static final int WARNING_PERCENT = 80;
    public static final int EXCEEDED_PERCENT = 100;
    public static final String FORECAST_METHOD =
            "linear_month_to_date: actual spend of the current month / elapsed days including today * days in the month";

    /** Share of the limit already spent, or null when there is no limit to compare with. */
    public static Long usedPercent(long limit, long actual) {
        return limit <= 0 ? null : actual * 100 / limit;
    }

    /** null, "warning" or "exceeded". Any spend against a 0 limit is exceeded. */
    public static String alert(long limit, long actual) {
        if (limit <= 0) return actual > 0 ? "exceeded" : null;
        long percent = actual * 100 / limit;
        if (percent >= EXCEEDED_PERCENT) return "exceeded";
        return percent >= WARNING_PERCENT ? "warning" : null;
    }

    /** Month-end forecast, or null without data: only the current month with recorded spend can be projected. */
    public static Long forecast(YearMonth month, LocalDate today, long actual) {
        if (actual <= 0 || !YearMonth.from(today).equals(month)) return null;
        int elapsed = today.getDayOfMonth();
        return (actual * month.lengthOfMonth() + elapsed / 2) / elapsed;
    }
}
