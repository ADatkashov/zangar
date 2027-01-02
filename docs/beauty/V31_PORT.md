# Beauty: port of the V3.1 screens

Owner task relayed by ZANGAR-ORCHESTRATOR (2027-01-02): Beauty is ported alongside Home Services.

## Who does what

- ZANGAR-CLIENT, ZANGAR-BUSINESS, ZANGAR-PRO, ZANGAR-CONTROL: the Beauty screens of their own app.
- ZANGAR-BEAUTY: this list, `services/beauty`, DEV data and API gaps. No app screens.
- ZANGAR-FIGMA: the frames and the acceptance verdicts.

## DEV for captures

- The lifecycle scenarios passed through the API (run 53187465569).
- `beauty-dev-demo.yml` keeps a QA salon linked to the Business and Pro fixture accounts; it leaves no lasting
  visits. Which data states each app needs is being collected from the app agents.

## Screens

A row with no V3.1 node has no frame in that list: under the owner's rule of 2027-01-01 the app owners build what the
frames show. Check the frame file before removing anything, because the list may lag.

Copied from `docs/design-system/IMPLEMENTATION_READINESS.md` on 2027-01-02. The registry lags behind the code (it lists
no files for Pro and Control although Beauty code exists there), so "no file listed" is not "not built"; no screen
here is a visual acceptance. The app owner corrects the registry.

### Client (ZANGAR-CLIENT), 42 screens

| id | screen | V3.1 node | registry status | files |
|---|---|---|---|---|
| CL-BE-001 | Home | 127:102912 | REFERENCE_IMPORTED | — |
| CL-BE-002 | Hub | 127:103172 | REFERENCE_IMPORTED | — |
| CL-BE-003 | Catalog | 127:104758 | REFERENCE_IMPORTED | — |
| CL-BE-004 | Search | — | REFERENCE_IMPORTED | — |
| CL-BE-005 | Filters | 127:104788 | REFERENCE_IMPORTED | — |
| CL-BE-006 | City | 127:102740 | REFERENCE_IMPORTED | — |
| CL-BE-007 | Salon services | 127:104809 | REFERENCE_IMPORTED | — |
| CL-BE-008 | Salon selected | 127:104809 | REFERENCE_IMPORTED | — |
| CL-BE-009 | Salon masters | 127:104828 | REFERENCE_IMPORTED | — |
| CL-BE-010 | Salon reviews | 127:104844 | REFERENCE_IMPORTED | — |
| CL-BE-011 | Salon about | 127:104861 | REFERENCE_IMPORTED | — |
| CL-BE-012 | Booking specialist | 127:104880 | REFERENCE_IMPORTED | — |
| CL-BE-013 | Booking slots | 127:104880 | REFERENCE_IMPORTED | — |
| CL-BE-014 | Slots empty | 127:104919 | REFERENCE_IMPORTED | — |
| CL-BE-015 | Booking confirm | 127:104905 | REFERENCE_IMPORTED | — |
| CL-BE-016 | Booking repeat | — | REFERENCE_IMPORTED | — |
| CL-BE-017 | Booking slot taken | 127:104919 | REFERENCE_IMPORTED | — |
| CL-BE-018 | Booking created | 127:104938 | REFERENCE_IMPORTED | — |
| CL-BE-019 | Booking detail | 1280:216029 | REFERENCE_IMPORTED | — |
| CL-BE-020 | Orders active | 127:105031 | REFERENCE_IMPORTED | — |
| CL-BE-021 | Orders history | — | REFERENCE_IMPORTED | — |
| CL-BE-022 | Reschedule | 127:104988 | REFERENCE_IMPORTED | — |
| CL-BE-023 | Cancel | 127:105008 | REFERENCE_IMPORTED | — |
| CL-BE-024 | Booking cancelled | 171:306559 | REFERENCE_IMPORTED | — |
| CL-BE-025 | Notifications | 171:306382 | REFERENCE_IMPORTED | — |
| CL-BE-026 | Notification settings | 127:104407 | REFERENCE_IMPORTED | — |
| CL-BE-027 | Chat | — | REFERENCE_IMPORTED | — |
| CL-BE-028 | Payment method | 127:104955 | REFERENCE_IMPORTED | — |
| CL-BE-029 | Payment processing | 1486:525177 | REFERENCE_IMPORTED | — |
| CL-BE-030 | Payment confirmed | 1486:525253 | REFERENCE_IMPORTED | — |
| CL-BE-031 | Payment disputed | 127:104976 | REFERENCE_IMPORTED | — |
| CL-BE-032 | Review | 127:105018 | REFERENCE_IMPORTED | — |
| CL-BE-033 | Review sent | — | REFERENCE_IMPORTED | — |
| CL-BE-034 | Favorites | — | REFERENCE_IMPORTED | — |
| CL-BE-035 | Favorites empty | — | REFERENCE_IMPORTED | — |
| CL-BE-036 | Guest gate | — | REFERENCE_IMPORTED | — |
| CL-BE-037 | Login phone | 127:102767 | BACKEND_INTEGRATED | ui/sign_in_screen.dart |
| CL-BE-038 | Login otp | 127:102778 | BACKEND_INTEGRATED | ui/sign_in_screen.dart |
| CL-BE-039 | State loading | — | REFERENCE_IMPORTED | — |
| CL-BE-040 | State empty | — | REFERENCE_IMPORTED | — |
| CL-BE-041 | State error | — | REFERENCE_IMPORTED | — |
| CL-BE-042 | State offline | 127:104674 | REFERENCE_IMPORTED | — |

### Business (ZANGAR-BUSINESS), 41 screens

| id | screen | V3.1 node | registry status | files |
|---|---|---|---|---|
| BZ-BE-001 | Dashboard | 127:143364 | FLUTTER_IMPLEMENTED | beauty/home_tab.dart |
| BZ-BE-002 | Calendar day | 127:143495 | REFERENCE_IMPORTED | — |
| BZ-BE-003 | Calendar week | 127:143597 | REFERENCE_IMPORTED | — |
| BZ-BE-004 | Calendar month | 127:144414 | REFERENCE_IMPORTED | — |
| BZ-BE-005 | Calendar filters | 127:143466 | FLUTTER_IMPLEMENTED | beauty/calendar/filters_sheet.dart |
| BZ-BE-006 | Appointment pending | 127:143971 | BACKEND_INTEGRATED | beauty/booking_screen.dart, beauty/booking_actions.dart |
| BZ-BE-007 | Appointment assigned | 127:143902 | BACKEND_INTEGRATED | beauty/booking_screen.dart, beauty/booking_actions.dart |
| BZ-BE-008 | Appointment payment | 127:143947 | BACKEND_INTEGRATED | beauty/booking_payment.dart |
| BZ-BE-009 | Assign specialist | 127:143971 | BACKEND_INTEGRATED | beauty/master_sheet.dart |
| BZ-BE-010 | Cancel confirm | 127:144019 | BACKEND_INTEGRATED | beauty/booking_actions.dart |
| BZ-BE-011 | Create services | 127:143861 | REFERENCE_IMPORTED | — |
| BZ-BE-012 | Create time | 127:143861 | REFERENCE_IMPORTED | — |
| BZ-BE-013 | Reschedule | 127:144075 | FLUTTER_IMPLEMENTED | beauty/reschedule_screen.dart |
| BZ-BE-014 | Block time | 127:143751 | FLUTTER_IMPLEMENTED | beauty/time_off_sheet.dart |
| BZ-BE-015 | Breaks | 127:144194 | REFERENCE_IMPORTED | — |
| BZ-BE-016 | Time off | 127:144222 | BACKEND_INTEGRATED | beauty/time_off_screen.dart, beauty/time_off_sheet.dart |
| BZ-BE-017 | Services | 127:144244 | BACKEND_INTEGRATED | beauty/services_screen.dart |
| BZ-BE-018 | Service editor | 127:144262 | FLUTTER_IMPLEMENTED | beauty/service_editor.dart, beauty/service_form.dart |
| BZ-BE-019 | Service photos | — | REFERENCE_IMPORTED | — |
| BZ-BE-020 | Addons | — | REFERENCE_IMPORTED | — |
| BZ-BE-021 | Service specialists | — | REFERENCE_IMPORTED | — |
| BZ-BE-022 | Specialists | 127:144095 | BACKEND_INTEGRATED | beauty/team_tab.dart |
| BZ-BE-023 | Invite | 127:144141 | FLUTTER_IMPLEMENTED | beauty/specialist_screen.dart, beauty/invite_card.dart |
| BZ-BE-024 | Specialist profile | 127:144122 | FLUTTER_IMPLEMENTED | beauty/specialist_screen.dart |
| BZ-BE-025 | Specialist schedule | 127:144194 | REFERENCE_IMPORTED | — |
| BZ-BE-026 | More | 127:144309 | FLUTTER_IMPLEMENTED | beauty/more_tab.dart |
| BZ-BE-027 | Salon profile | 127:144281 | FLUTTER_IMPLEMENTED | beauty/salon_screen.dart, beauty/salon_form.dart |
| BZ-BE-028 | Branches | — | REFERENCE_IMPORTED | — |
| BZ-BE-029 | Hours | 127:144153 | BACKEND_INTEGRATED | beauty/hours_screen.dart, beauty/hours_form.dart |
| BZ-BE-030 | Rooms | — | REFERENCE_IMPORTED | — |
| BZ-BE-031 | Booking rules | — | REFERENCE_IMPORTED | — |
| BZ-BE-032 | Clients | — | REFERENCE_IMPORTED | — |
| BZ-BE-033 | Client card | — | REFERENCE_IMPORTED | — |
| BZ-BE-034 | Finance | 127:144335 | FLUTTER_IMPLEMENTED | beauty/money/finance_screen.dart |
| BZ-BE-035 | Analytics | 127:144372 | REFERENCE_IMPORTED | — |
| BZ-BE-036 | Period | — | REFERENCE_IMPORTED | — |
| BZ-BE-037 | Reviews | 127:144392 | BACKEND_INTEGRATED | beauty/reviews_screen.dart |
| BZ-BE-038 | Notifications | 127:144405 | REFERENCE_IMPORTED | — |
| BZ-BE-039 | Chats | — | REFERENCE_IMPORTED | — |
| BZ-BE-040 | Chat | — | REFERENCE_IMPORTED | — |
| BZ-BE-041 | Workspace | — | BACKEND_INTEGRATED | shell/workspace_switch_button.dart |

### Pro (ZANGAR-PRO), 27 screens

| id | screen | V3.1 node | registry status | files |
|---|---|---|---|---|
| PR-BE-001 | Today | 127:204093 | REFERENCE_IMPORTED | — |
| PR-BE-002 | Calendar day | 127:204245 | REFERENCE_IMPORTED | — |
| PR-BE-003 | Calendar week | 127:204261 | REFERENCE_IMPORTED | — |
| PR-BE-004 | Calendar month | — | REFERENCE_IMPORTED | — |
| PR-BE-005 | Detail assigned | 127:204180 | REFERENCE_IMPORTED | — |
| PR-BE-006 | Detail accepted | 167:292881 | REFERENCE_IMPORTED | — |
| PR-BE-007 | Detail arrived | — | REFERENCE_IMPORTED | — |
| PR-BE-008 | Detail in progress | 127:204202 | REFERENCE_IMPORTED | — |
| PR-BE-009 | Addon approval | — | REFERENCE_IMPORTED | — |
| PR-BE-010 | Detail completed | 127:204213 | REFERENCE_IMPORTED | — |
| PR-BE-011 | Late | — | REFERENCE_IMPORTED | — |
| PR-BE-012 | No show | — | REFERENCE_IMPORTED | — |
| PR-BE-013 | Cancel reschedule | — | REFERENCE_IMPORTED | — |
| PR-BE-014 | Complete confirm | 171:365995 | REFERENCE_IMPORTED | — |
| PR-BE-015 | Chats | — | REFERENCE_IMPORTED | — |
| PR-BE-016 | Chat | — | REFERENCE_IMPORTED | — |
| PR-BE-017 | Income | 127:204272 | REFERENCE_IMPORTED | — |
| PR-BE-018 | Income period | — | REFERENCE_IMPORTED | — |
| PR-BE-019 | Profile | 127:204283 | REFERENCE_IMPORTED | — |
| PR-BE-020 | Profile edit | — | REFERENCE_IMPORTED | — |
| PR-BE-021 | Portfolio | — | REFERENCE_IMPORTED | — |
| PR-BE-022 | Services | — | REFERENCE_IMPORTED | — |
| PR-BE-023 | Schedule | 127:204304 | REFERENCE_IMPORTED | — |
| PR-BE-024 | Reviews | 127:204314 | REFERENCE_IMPORTED | — |
| PR-BE-025 | Notifications | 127:204322 | REFERENCE_IMPORTED | — |
| PR-BE-026 | Invite | 127:204295 | REFERENCE_IMPORTED | — |
| PR-BE-027 | Workspace | — | REFERENCE_IMPORTED | — |

### Control (ZANGAR-CONTROL), 33 screens

| id | screen | V3.1 node | registry status | files |
|---|---|---|---|---|
| CT-BE-001 | Dashboard all | — | REFERENCE_IMPORTED | — |
| CT-BE-002 | Dashboard home | 127:245600 | REFERENCE_IMPORTED | — |
| CT-BE-003 | Dashboard beauty | 127:247710 | REFERENCE_IMPORTED | — |
| CT-BE-004 | Salons | 127:247763 | REFERENCE_IMPORTED | — |
| CT-BE-005 | Salon detail | 127:247831 | REFERENCE_IMPORTED | — |
| CT-BE-006 | Salon create | 127:247870 | REFERENCE_IMPORTED | — |
| CT-BE-007 | Salon branches | — | REFERENCE_IMPORTED | — |
| CT-BE-008 | Specialists | 127:247936 | REFERENCE_IMPORTED | — |
| CT-BE-009 | Specialist detail | — | REFERENCE_IMPORTED | — |
| CT-BE-010 | Portfolio | — | REFERENCE_IMPORTED | — |
| CT-BE-011 | Services | 127:247980 | REFERENCE_IMPORTED | — |
| CT-BE-012 | Categories | 127:248224 | REFERENCE_IMPORTED | — |
| CT-BE-013 | Category edit | — | REFERENCE_IMPORTED | — |
| CT-BE-014 | Appointments | 127:248080 | REFERENCE_IMPORTED | — |
| CT-BE-015 | Appointments history | — | REFERENCE_IMPORTED | — |
| CT-BE-016 | Appointment detail | 127:248158 | REFERENCE_IMPORTED | — |
| CT-BE-017 | Reviews | 127:248180 | REFERENCE_IMPORTED | — |
| CT-BE-018 | Complaints | — | REFERENCE_IMPORTED | — |
| CT-BE-019 | Dispute detail | — | REFERENCE_IMPORTED | — |
| CT-BE-020 | Restrictions | — | REFERENCE_IMPORTED | — |
| CT-BE-021 | Restriction new | 127:247889 | REFERENCE_IMPORTED | — |
| CT-BE-022 | Audit | 127:248254 | REFERENCE_IMPORTED | — |
| CT-BE-023 | Domains | — | REFERENCE_IMPORTED | — |
| CT-BE-024 | Domain cities | — | REFERENCE_IMPORTED | — |
| CT-BE-025 | Domain companies | — | REFERENCE_IMPORTED | — |
| CT-BE-026 | Domain flags | 127:247516 | REFERENCE_IMPORTED | — |
| CT-BE-027 | Domain rules | — | REFERENCE_IMPORTED | — |
| CT-BE-028 | Domain notifications | — | REFERENCE_IMPORTED | — |
| CT-BE-029 | State loading | — | REFERENCE_IMPORTED | — |
| CT-BE-030 | State empty | — | REFERENCE_IMPORTED | — |
| CT-BE-031 | State error | — | REFERENCE_IMPORTED | — |
| CT-BE-032 | State offline | — | REFERENCE_IMPORTED | — |
| CT-BE-033 | State partial | — | REFERENCE_IMPORTED | — |
