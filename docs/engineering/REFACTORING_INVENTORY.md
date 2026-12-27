# Initial inventory

Base `188596a9e6f2214ae66e552490cf7be71793a3ca`. 2052 tracked files, including 71 SQL
files (2204 lines). Reproduce by running a copy of scripts/refactoring_metrics.py
from a clean checkout of that SHA with the parser versions in its docstring.
The local inventory.csv contains one row per file. Binary files containing NUL
have byte counts only.

| Language | Files | Lines | Bytes | Classes and related declarations | Method bodies | Longest | CC estimate | Weighted decisions | Max depth | Max types | Repeated windows |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Java |290|35460|2111201|691|2746|107|5430|3706|4|101|2030|
| Dart |404|122939|4925760|1107|4124|1256|11342|9450|6|81|3119|

No parser errors. CC counts method/constructor declarations in Java or function
bodies in Dart plus selected control branches and logical operators. Weighted
decisions sum one plus branch nesting as a cognitive complexity proxy. Type
identifiers per class approximate coupling. Repeated windows count all occurrences
of identical overlapping ten nonblank trimmed lines including imports and comments.
These estimates cannot establish runtime dependencies, dead code or coverage.
No JaCoCo or LCOV result identified. Capture tests include 126 skip conditions
on shotsEnabled and three on missing output/fonts. Further skip review pending.

## Over 1000 lines

| File | Lines | Bytes | Longest method | CC estimate | First boundary to review |
|---|---:|---:|---:|---:|---|
| apps/zangar_business/lib/onboarding/onboarding_flow.dart | 1234 | 40921 | 142 | 172 | Onboarding steps |
| apps/zangar_business/lib/ui/employee_screen.dart | 1141 | 48514 | 209 | 145 | Employee permissions |
| apps/zangar_business/lib/ui/order_screen.dart | 1258 | 50032 | 384 | 169 | Order state actions |
| apps/zangar_business/lib/ui/service_wizard.dart | 1114 | 36894 | 155 | 119 | Wizard validation |
| apps/zangar_business/lib/ui/services_screen.dart | 1343 | 45424 | 209 | 149 | Catalog editor |
| apps/zangar_business/lib/ui/strings.dart | 1952 | 118402 | 14 | 53 | Localized resources |
| apps/zangar_client/lib/disputes/thread_screens.dart | 1230 | 46015 | 177 | 94 | Thread composer |
| apps/zangar_control/lib/shell/overview_screen.dart | 1120 | 36048 | 201 | 123 | Overview cards |
| apps/zangar_control/lib/ui/finance_screen.dart | 1010 | 41718 | 162 | 116 | Settlement views |
| apps/zangar_control/lib/ui/orders_screen.dart | 1958 | 66584 | 296 | 163 | Filters and detail |
| apps/zangar_control/lib/ui/strings.dart | 2035 | 105463 | 10 | 8 | Localized resources |
| apps/zangar_pro/lib/shell/profile_screen.dart | 1529 | 55091 | 166 | 86 | Profile settings |
| apps/zangar_pro/lib/ui/dashboard_screen.dart | 1238 | 44594 | 438 | 82 | Dashboard cards |
| apps/zangar_pro/lib/ui/job_screen.dart | 4988 | 176803 | 876 | 339 | Problem, reschedule, client and final report routes |
| apps/zangar_pro/lib/ui/jobs_screen.dart | 1007 | 32918 | 233 | 112 | Job list filters |
| apps/zangar_pro/lib/ui/pro_chrome.dart | 1090 | 38618 | 115 | 82 | Navigation components |
| apps/zangar_pro/lib/ui/schedule_screen.dart | 1126 | 40648 | 293 | 88 | Calendar views |
| apps/zangar_pro/lib/ui/strings.dart | 1913 | 111931 | 15 | 33 | Localized resources |
| apps/zangar_pro/test/design_shots_test.dart | 1342 | 50098 | 1256 | 64 | Capture fixtures (test) |
| packages/zangar_design/lib/src/checkout/checkout_components.dart | 1764 | 55662 | 124 | 78 | Checkout sections |
| services/home-services/src/main/java/com/zangar/homeservices/booking/BookingRepository.java | 1594 | 107492 | 51 | 248 | Event and photo SQL |
| services/home-services/src/main/java/com/zangar/homeservices/booking/BookingService.java | 1300 | 75570 | 29 | 322 | Assignment and lifecycle orchestration |

Other long files are generated pub lockfiles, historical handoff, the declarative
Home Services OpenAPI contract and DEV capture tooling. Keep contracts intact.
Review capture tooling separately from production applications.
Next Java services include PaymentsService (729), AppointmentService (647),
OnboardingService (387), PromoService (366) and OrdersService (339).
