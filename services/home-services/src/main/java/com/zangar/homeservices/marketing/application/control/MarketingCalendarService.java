package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.application.CalendarModels.Calendar;
import com.zangar.homeservices.marketing.application.CalendarModels.CalendarItem;
import com.zangar.homeservices.marketing.infrastructure.MarketingCalendarRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** The marketing calendar read model. */
@Service
public class MarketingCalendarService {
    private static final int LIMIT = 500;
    private static final int MAX_DAYS = 400;

    private final MarketingCalendarRepository repository;

    MarketingCalendarService(MarketingCalendarRepository repository) {
        this.repository = repository;
    }

    public Calendar calendar(OffsetDateTime from, OffsetDateTime to) {
        if (!to.isAfter(from) || to.isAfter(from.plusDays(MAX_DAYS))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The calendar period is invalid");
        }
        List<CalendarItem> items = repository.items(from, to, LIMIT + 1);
        boolean truncated = items.size() > LIMIT;
        return new Calendar(WireTime.iso(from), WireTime.iso(to), truncated ? items.subList(0, LIMIT) : items, truncated);
    }
}
