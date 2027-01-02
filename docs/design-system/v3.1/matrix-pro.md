# ZANGAR Pro: V3 screens to Flutter and backend (V3.1 matrix)

Part of [matrix.md](matrix.md), which explains the columns. Figma file `7kPoFF8gwuCOJSOe2rkZzU`. Flutter paths are relative to
`apps/zangar_pro/lib/`, tests to `apps/zangar_pro/test/`. Endpoints without a prefix are Home Services `/api/v1`; `B:` Beauty; `F:` feature-flags.

## Sign-in and account states (81:32661)

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 81:32662; 81:32676; 81:32709..32836 | Splash, phone, 6-digit OTP (Keycloak) | shell/splash.dart<br>ui/sign_in_screen.dart<br>auth/pro_auth.dart | none (no REST call) | n/a<br>Note: Keycloak | none | splash_test.dart, otp_page_test.dart |
| 81:32880 waiting; 81:32912 invitation; 81:32946; 81:32974 | Accept company invitation | ui/restricted_state.dart<br>ui/pro_centered_state.dart | GET /pro/me<br>POST /pro/invite/accept | pro | home_services.enabled | state_coverage_test.dart |
| 81:33006 restricted; 81:33038 deactivated | Blocked account states | ui/restricted_state.dart | GET /pro/me | pro | none | state_coverage_test.dart |

## Today, assignment, job

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 81:1923/2055/2184/2302 (dark 81:2425.., KK 81:2499..); variant A 81:6807 | Today with current job by stage | ui/dashboard_screen.dart<br>ui/dashboard_today.dart<br>ui/job_screen.dart | GET /pro/jobs<br>GET /pro/me | pro<br>Note: Jobs carry no price | none | shell_test.dart, job_active_summary_test.dart, design_shots_test.dart |
| 81:7118; urgent 81:7216; details 81:7298; decline 81:7374; accepted 81:7437 | Accept or decline | ui/job_decline_screen.dart<br>ui/assigned_job_card.dart | POST /pro/jobs/{id}/accept<br>POST /pro/jobs/{id}/decline<br>GET /pro/jobs/{id}/problem-photos (not called by app)<br>GET /pro/jobs/{id}/problem-photos/{photoId}/view | pro<br>Note: Assigned specialist only | none | jobs_api_test.dart, navigation_flows_test.dart |
| 81:7553; stage slides | Depart, arrive, start; share location and open navigator. V3.1 details `167:291232` (en route), `167:291467` (arrived); no details frame for in progress, layout unchanged | ui/job_action_bar.dart<br>ui/location_sharing_card.dart<br>location/location_sharing.dart<br>ui/job_maps.dart<br>ui/job_accepted_view.dart | POST /pro/jobs/{id}/depart<br>POST /pro/jobs/{id}/arrive<br>POST /pro/jobs/{id}/start<br>PUT /pro/jobs/{id}/location<br>DELETE /pro/jobs/{id}/location | pro<br>Note: Opt-in, foreground, en route only | none | location_sharing_test.dart, jobs_api_test.dart |
| 81:7669 cancelled; 81:7729 no longer assigned; 409 81:40105 | Lost job states | ui/job_gone_view.dart<br>ui/job_cancellation_card.dart | GET /pro/jobs | pro | none | realtime_wiring_test.dart, state_coverage_test.dart |
| 81:12866; photo viewer 81:12968; map 81:12992; call 81:13034 | Details, client photos, route, call (test mode). V3.1 viewer `127:202830` | ui/job_client_screen.dart<br>ui/job_map_screen.dart<br>ui/job_call_dialog.dart<br>ui/client_photos_card.dart<br>ui/photo_viewer_screen.dart | GET /me/geo/route (not called by app)<br>POST /pro/jobs/{id}/call | guest, pro<br>Note: Route geometry from /me/geo/route (consumer and pro roles) | none | maps_test.dart |
| 81:13095; 81:13141; 81:13182; 81:13228 | Chat with client | ui/job_chat_route.dart<br>ui/job_chat.dart<br>jobs/chat_services.dart | GET /pro/jobs/{id}/chat<br>POST /pro/jobs/{id}/chat/messages<br>PUT /pro/jobs/{id}/chat/receipts | pro<br>Note: Text only; closed by order state | none | order_chat_test.dart, order_chat_shots_test.dart |
| 81:13273 reschedule; 81:13337 problem | Request reschedule, report problem | ui/job_reschedule_screen.dart<br>ui/job_problem_screen.dart<br>jobs/job_support_api.dart | POST /pro/jobs/{id}/reschedule-request<br>POST /pro/jobs/{id}/problem | pro<br>Note: A request only; no photo on problem | none | job_support_transport_test.dart |

## Price, finish, money

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 81:13381..13962 | Estimate editor, lines, preview, waiting, approved/rejected, withdraw | ui/estimate_editor_screen.dart<br>ui/estimate_line_screen.dart<br>ui/estimate_preview_screen.dart<br>ui/estimate_detail_screen.dart | GET /pro/jobs/{id}/estimates<br>POST /pro/jobs/{id}/estimates<br>PUT /pro/jobs/{id}/estimates/{estimateId}<br>POST /pro/jobs/{id}/estimates/{estimateId}/withdraw | pro<br>Note: Client approves | none | estimate_detail_test.dart |
| 81:24285..24509 | Before/after photos, upload, failure. V3.1 `127:203188`, `127:203207`, `127:203228`, `127:203249`, `127:203272`; captures design/verification/pro/v31-jobstates/ | ui/photos_section.dart<br>ui/photo_upload_queue.dart<br>jobs/job_photo_api.dart<br>ui/photo_kind_screen.dart<br>ui/photo_preview_screen.dart<br>ui/photo_viewer_screen.dart | GET /pro/jobs/{id}/photos<br>POST /pro/jobs/{id}/photos<br>POST /pro/jobs/{id}/photos/{photoId}/confirm<br>GET /pro/jobs/{id}/photos/{photoId}/view | pro | none | photos_test.dart, photo_multi_pick_test.dart |
| 81:24541; 81:24616; 81:24682; 81:24732; 81:25127 | Stages, comment, review, complete, report. V3.1 report `127:203412`: no stages row (the app has no stages screen, `127:203280`/`1357:512777` not ported), no problem row (server refuses on completed) | ui/job_completion_screen.dart<br>ui/job_final_report_screen.dart<br>ui/completed_job_screen.dart<br>ui/job_report_view.dart | GET /pro/jobs/{id}/work-report (not called by app)<br>POST /pro/jobs/{id}/stages (not called by app)<br>PATCH /pro/jobs/{id}/stages/{stageId} (not called by app)<br>PUT /pro/jobs/{id}/master-comment (not called by app)<br>POST /pro/jobs/{id}/complete | pro | none | navigation_flows_test.dart |
| 81:24774..25091 | Collect and confirm money; company confirms; amount changed; refunded | ui/payment_confirm_screen.dart<br>ui/job_payment_card.dart<br>jobs/payment_api.dart | GET /pro/jobs/{id}/payment<br>POST /pro/jobs/{id}/payment/confirm | pro<br>Note: Confirm only if company made this specialist a collector (else 403 not_collector) | none | payment_test.dart |

## Orders tab, schedule, income

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 113:28399/28413/28427/28441/28455 | Orders: all, new, active, history, filters | ui/jobs_screen.dart<br>ui/job_list.dart<br>ui/job_filter_screen.dart | GET /pro/jobs | pro<br>Note: Filtering on device | none | job_filter_test.dart, job_card_columns_test.dart |
| 81:25221; 81:25349; 81:25457; 81:25660; 81:25782 | Day, week, month, history, filters | ui/schedule_screen.dart<br>ui/schedule_day_view.dart<br>ui/schedule_month_view.dart | GET /pro/jobs | pro | none | schedule_format_test.dart, schedule_dark_contrast_test.dart |
| 81:25902; 81:25950; 81:26087 | Company hours (read only), availability | ui/work_schedule_screen.dart<br>ui/availability_screen.dart | GET /pro/schedule<br>PUT /pro/availability | pro<br>Note: No "add available time" API | home_services.enabled | work_schedule_test.dart |
| 81:26164; 81:26292; 81:26390 | Income | ui/income_screen.dart | GET /pro/jobs<br>GET /pro/jobs/{id}/payment | pro<br>Note: Client payments of last 40 completed orders, not earnings | none | income_test.dart |

## Profile and support

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 81:33071; 81:33222; 81:33282; 81:33331 | Profile, verification status, company, specialization | shell/profile_screen.dart<br>shell/profile_my_data_screen.dart<br>shell/profile_company_screen.dart<br>shell/profile_specialization_screen.dart | GET /pro/me | pro<br>Note: Read only; no document upload API | none | account_pages_test.dart |
| 81:33391; 81:33436 | Rating and reviews | ui/rating_screen.dart<br>ui/reviews_screen.dart<br>ui/review_details_screen.dart | GET /pro/reviews | pro<br>Note: No reply endpoint | none | rating_screen_test.dart, review_card_test.dart |
| 81:33508..33693 | Settings, language, theme, sign out | shell/profile_app_settings_screen.dart<br>shell/app_settings.dart | none (no REST call) | n/a<br>Note: Device only | none | profile_app_settings_test.dart |
| 81:33739; 81:33783; 81:33822 | Security, passkey, app lock (no session list) | shell/profile_security_screens.dart<br>shell/profile_passkey_screen.dart | none (no REST call) | n/a<br>Note: Pro app deliberately shows no session list and calls no /me/security endpoint; passkeys go through the Identity SDK (Keycloak). /me/security would be reachable only through the default consumer role | none | app_lock_wiring_test.dart |
| 81:33860; 81:33921; 81:33970; 81:34018 | Support requests | shell/profile_help_screen.dart<br>ui/support_screen.dart<br>ui/support_create_screen.dart | GET /pro/support-requests<br>PUT /pro/support-requests/{id}<br>GET /pro/support-requests/{id}/messages<br>POST /pro/support-requests/{id}/messages | pro<br>Note: No attachments for Pro | none | job_support_transport_test.dart |
| 81:34070; 81:34103 | Disputes | ui/disputes_screen.dart<br>ui/dispute_details_screen.dart | GET /pro/disputes<br>GET /pro/disputes/{id}/messages<br>POST /pro/disputes/{id}/messages | pro<br>Note: Text only | none | accessibility_test.dart |
| 81:34166; 81:34237 | Notifications | ui/notifications_screen.dart | GET /pro/notifications<br>POST /pro/notifications/read<br>POST /pro/notifications/{id}/read | pro | none | realtime_wiring_test.dart |

## Beauty specialist (81:38460; not active in Production)

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 81:38461..38879 | Today, new, detail, decline, in progress, done, cancelled/no-show, list | beauty/home_tab.dart<br>beauty/appointment_screen.dart<br>beauty/bookings_tab.dart | B:GET /pro/appointments<br>B:GET /pro/appointments/{id}<br>B:POST /pro/appointments/{id}/accept<br>B:POST /pro/appointments/{id}/decline<br>B:POST /pro/appointments/{id}/start<br>B:POST /pro/appointments/{id}/complete | pro<br>Note: Server returns client name + masked phone; Pro app does not show them today | ZANGAR_BEAUTY_URL | beauty_test.dart, beauty_capture_test.dart |
| 81:39003; 81:39106; 81:39440 | Calendar and read-only schedule | beauty/calendar_tab.dart<br>beauty/schedule_screen.dart | B:GET /pro/schedule<br>B:PUT /pro/availability | pro<br>Note: Salon sets schedule | ZANGAR_BEAUTY_URL, beauty.enabled | beauty_test.dart |
| 81:39198; 81:39270; 81:39399; 81:39482; 81:39520 | Income, profile, invite code, reviews, notifications | beauty/income_tab.dart<br>beauty/profile_tab.dart<br>beauty/invite.dart<br>beauty/reviews_screen.dart<br>beauty/notifications_screen.dart | B:GET /pro/me<br>B:POST /pro/invite/accept<br>B:GET /pro/reviews<br>B:GET /pro/notifications<br>B:POST /pro/notifications/read | pro, consumer/pro | ZANGAR_BEAUTY_URL, beauty.enabled | beauty_test.dart |

## System states (81:39580)

| Figma screen | Scenario | Flutter | API | Role (server) | Flag / build switch | Tests |
|---|---|---|---|---|---|---|
| 81:39581..40207 | Loading, empty, errors, offline, conflict, slide armed | ui/load_error_state.dart<br>ui/jobs_empty_state.dart<br>ui/dashboard_states.dart | none (no REST call) | n/a<br>Note: "Offline with last data" 81:39901 needs a cache the app lacks | none | state_coverage_test.dart |
| 81:40305; 81:40338; 81:40371; 81:40404 | Empty history/reviews, location denied, Beauty disabled | ui/jobs_empty_state.dart<br>location/location_sharing.dart<br>beauty/workspaces.dart | none (no REST call) | n/a | none | workspace_test.dart, state_coverage_test.dart |
