package com.zangar.homeservices;

import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import java.util.EnumSet;
import java.util.Set;
import org.junit.jupiter.api.Test;
import static com.zangar.homeservices.partners.application.PartnerAccess.allows;
import static com.zangar.homeservices.partners.domain.Permission.*;
import static org.assertj.core.api.Assertions.assertThat;

/** ADR 015 permission matrix, one assertion per role and permission (no database). */
class PartnerAccessTest {
    private static Set<Permission> granted(PartnerRole role) {
        Set<Permission> out = EnumSet.noneOf(Permission.class);
        for (Permission p : Permission.values()) if (allows(role, p)) out.add(p);
        return out;
    }

    @Test
    void ownerHoldsEveryPermission() {
        assertThat(granted(PartnerRole.OWNER)).containsExactlyInAnyOrder(Permission.values());
    }

    @Test
    void managerCannotWriteFinanceOrManageMembersOrEditProfile() {
        assertThat(granted(PartnerRole.MANAGER)).containsExactlyInAnyOrder(OFFERS_READ, OFFERS_WRITE, SCHEDULE_READ,
                SCHEDULE_WRITE, SCHEDULE_WRITE_OWN, BOOKINGS_READ, BOOKINGS_READ_ALL, BOOKINGS_WRITE, BOOKINGS_WRITE_ASSIGNED, BOOKINGS_COMPLETE, DISPUTES_READ,
                DISPUTES_WRITE, FINANCE_READ, PAYMENTS_CONFIRM, MEMBERS_INVITE_LOW, PROFILE_READ);
        assertThat(allows(PartnerRole.MANAGER, FINANCE_WRITE)).isFalse();
        assertThat(allows(PartnerRole.MANAGER, MEMBERS_MANAGE)).isFalse();
        assertThat(allows(PartnerRole.MANAGER, PROFILE_WRITE)).isFalse();
    }

    @Test
    void staffWorksOnlyOnOwnScheduleAndAssignedBookings() {
        assertThat(granted(PartnerRole.STAFF)).containsExactlyInAnyOrder(OFFERS_READ, SCHEDULE_READ, SCHEDULE_WRITE_OWN,
                BOOKINGS_READ, BOOKINGS_WRITE_ASSIGNED, DISPUTES_READ);
        assertThat(allows(PartnerRole.STAFF, SCHEDULE_WRITE)).isFalse();
        assertThat(allows(PartnerRole.STAFF, BOOKINGS_WRITE)).isFalse();
        assertThat(allows(PartnerRole.STAFF, FINANCE_READ)).isFalse();
    }

    @Test
    void viewerOnlyReads() {
        assertThat(granted(PartnerRole.VIEWER)).containsExactlyInAnyOrder(OFFERS_READ, SCHEDULE_READ, BOOKINGS_READ, BOOKINGS_READ_ALL, DISPUTES_READ);
    }

    @Test
    void financeIsHiddenFromStaffAndViewer() {
        for (PartnerRole r : new PartnerRole[] {PartnerRole.STAFF, PartnerRole.VIEWER}) {
            assertThat(allows(r, FINANCE_READ)).as(r + " finance read").isFalse();
            assertThat(allows(r, FINANCE_WRITE)).as(r + " finance write").isFalse();
        }
    }

    @Test
    void unknownInputIsDenied() {
        assertThat(allows(null, OFFERS_READ)).isFalse();
        assertThat(allows(PartnerRole.OWNER, null)).isFalse();
    }
}
