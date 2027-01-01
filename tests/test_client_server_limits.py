"""Every input length, list cap and upload bound an app repeats must still be the server's.

Each file lists its literals in source order with the Java rule they mirror. A new or changed literal on either
side fails here. `at_most` marks an app limit that is deliberately stricter; `ui` one the server does not state.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
JAVA = ROOT / "services/home-services/src/main/java/com/zangar/homeservices"

# The ways a limit is written in Dart. A new way of writing one must be added here.
LITERAL = re.compile(
    r"(?:\bmaxLength: *(?:canEdit \? *)?|LengthLimitingTextInputFormatter\(|\b(?:limit|cap|max): *|_check\(s, |"
    r"\bint max = |this\.maxLength = |\b(?:static )?const (?:int )?_?max\w* = |'mkt-f-(?:cta|title)-'\) \? |"
    r"c == _cities \? null : )(\d[\d* ]*)")


def field(path, name, root=JAVA):
    """The @Size/@Max bound of `Record.component`."""
    record, component = name.split(".")
    source = (root / path).read_text()
    start = re.search(rf"record {record}\(", source).end()
    depth, angle, last, parts = 1, 0, start, []
    for i in range(start, len(source)):
        ch = source[i]
        if ch == '"':
            continue
        depth += {"(": 1, ")": -1}.get(ch, 0)
        angle += {"<": 1, ">": -1}.get(ch, 0)
        if depth == 0 or (ch == "," and depth == 1 and angle == 0):
            parts.append(source[last:i])
            last = i + 1
        if depth == 0:
            break
    declared = next(p for p in parts if p.split()[-1] == component)
    return int(re.search(r"@(?:Size\([^)]*?max *= *|Max\()([\d_]+)", declared).group(1))


def java(path, pattern):
    """The first group of `pattern` in a Java source: a constant, a LIMIT or a length check."""
    match = re.search(pattern, (JAVA / path).read_text())
    assert match, f"{path}: {pattern} is gone; update this test and the apps that mirror it"
    value = 1
    for factor in match.group(1).split("*"):
        value *= int(factor.strip().replace("_", ""))
    return value


BEAUTY = ROOT / "services/beauty/src/main/java/com/zangar/beauty"


def beauty(path, name):
    return lambda: field(path, name, BEAUTY)


BEAUTY_SERVICE = "catalog/domain/ServiceWrite.java"
BEAUTY_PARTNER = "partner/application/PartnerProfileWrite.java"
BEAUTY_CREATE = "partner/application/PartnerCreate.java"
BEAUTY_ADMINS = "operators/api/control/AdminsController.java"
BEAUTY_BLOCK = "clients/api/control/ControlClientBlockController.java"
BEAUTY_VISIT = "appointment/api/client/ClientAppointmentController.java"
BEAUTY_PROMO = "promo/api/client/ClientPromoController.java"


def at_most(rule):
    return ("at_most", rule)


def ui(value):
    return ("ui", value)


def digits(rule):
    return lambda: len(str(rule()))


def F(path, name):
    return lambda: field(path, name)


def J(path, pattern):
    return lambda: java(path, pattern)


BOOKING = "booking/application/Dtos.java"
OFFER = "catalog/application/OfferDtos.java"
EDITOR = "catalog/application/ControlCatalogDtos.java"
ONBOARDING = "onboarding/application/OnboardingModels.java"
JOB = "jobs/application/JobDtos.java"
HOME = "home/application/HomeAdminViews.java"
BANNER = "catalog/application/BannerViews.java"

query = J("web/ControlQuery.java", r"t\.length\(\) > (\d+)")
catalog_query = J("catalog/application/CatalogBrowseService.java", r"query\.length\(\) > (\d+)")
photo_bytes = F(BOOKING, "RequestOrderPhoto.sizeBytes")
thread_photos = J("disputes/application/DisputeThreads.java", r"MAX_THREAD_PHOTOS = (\d+)")
thread_body = F(BOOKING, "ThreadMessageInput.body")
support_message = F("support/application/SupportModels.java", "SupportInput.message")
support_reply = F("support/api/control/ControlSupportController.java", "ReplyInput.reply")
payment_reason = F("payments/api/shared/DirectPaymentRequests.java", "Reason.reason")
finance_reason = F("payments/api/control/ControlFinanceController.java", "ReasonBody.reason")
dispute_resolution = F("disputes/api/control/ControlDisputeController.java", "DecisionBody.resolution")
operator_reason = F("operators/application/AdminDtos.java", "Reason.reason")
operator_query = J("operators/api/control/AdminsController.java", r"q\.length\(\) > (\d+)")
history_query = J("booking/application/control/ControlBookingService.java", r"q\.length\(\) > (\d+)")
subject = F("specialists/application/SpecialistDtos.java", "LinkSpecialist.memberSubject")
category_title = F("catalog/application/CatalogDtos.java", "CategoryInput.titleRu")
service_title = F(OFFER, "CreateOffer.title")
service_summary = F(OFFER, "CreateOffer.summary")
master_name = F(OFFER, "CreateOffer.masterName")
TRUST = "trust/application/TrustDtos.java"
POLICY = "trust/application/PolicyDtos.java"
page_limit = J("booking/application/control/ControlBookingService.java", r"limit > (\d+)")

MARKETING = "marketing/api/control/"


def marketing(controller, name):
    return F(f"{MARKETING}{controller}.java", name)


def deep_link(pattern, plus=0):
    """A length from a regexp of the deep link body; `plus` counts the characters before the bounded group."""
    return lambda: java(f"{MARKETING}DeepLinkControlController.java", pattern) + plus


def slug():
    """`^[a-z][a-z-]{1,N}$`: one leading letter plus N."""
    return java(f"{MARKETING}BudgetControlController.java", r'SLUG = "[^"]*\{1,(\d+)\}') + 1


def lead(component):
    return marketing("PartnerLeadControlController", f"LeadBody.{component}")


def observation(component):
    return marketing("MarketIntelligenceControlController", f"ObservationBody.{component}")

APPS = {
    "apps/zangar_business/lib/beauty/booking_payment.dart": [
        beauty("payment/api/business/BusinessPaymentController.java", "RejectWrite.reason")],
    "apps/zangar_business/lib/beauty/final_price.dart": [
        beauty("payment/api/business/BusinessPaymentController.java", "FinalPriceWrite.amountTenge")],
    "apps/zangar_business/lib/beauty/new_specialist_screen.dart": [
        beauty("partner/application/SpecialistWrite.java", "SpecialistWrite.name")],
    "apps/zangar_business/lib/beauty/salon_form.dart": [
        beauty(BEAUTY_PARTNER, "PartnerProfileWrite.name"), beauty(BEAUTY_PARTNER, "PartnerProfileWrite.addressText")],
    "apps/zangar_business/lib/beauty/service_form.dart": [
        beauty(BEAUTY_SERVICE, "ServiceWrite.priceFromTenge"), beauty(BEAUTY_SERVICE, "ServiceWrite.durationMinutes"),
        beauty(BEAUTY_SERVICE, "ServiceWrite.bufferMinutes"), beauty(BEAUTY_SERVICE, "ServiceWrite.titleRu"),
        beauty(BEAUTY_SERVICE, "ServiceWrite.descriptionRu"), beauty(BEAUTY_SERVICE, "ServiceWrite.titleKk"),
        beauty(BEAUTY_SERVICE, "ServiceWrite.titleEn"), beauty(BEAUTY_SERVICE, "ServiceWrite.descriptionKk"),
        beauty(BEAUTY_SERVICE, "ServiceWrite.descriptionEn")],
    "apps/zangar_business/lib/beauty/time_off_sheet.dart": [
        beauty("appointment/api/business/BusinessAppointmentController.java", "TimeOffWrite.reason")],
    "apps/zangar_business/lib/beauty/walk_in_screen.dart": [
        beauty("appointment/api/business/WalkInController.java", "WalkInWrite.clientName"),
        beauty("appointment/api/business/WalkInController.java", "WalkInWrite.clientPhone")],
    "apps/zangar_business/lib/onboarding/onboarding_fields.dart": [
        F(ONBOARDING, "Representative.firstName"), F(ONBOARDING, "Representative.lastName"),
        F(ONBOARDING, "Representative.patronymic"), F(ONBOARDING, "Representative.email"),
        F(ONBOARDING, "Representative.position"), ui(12), F(ONBOARDING, "Company.officialName"),
        F(ONBOARDING, "Profile.tradeName"), F(ONBOARDING, "Profile.description"), F(ONBOARDING, "Profile.address")],
    "apps/zangar_business/lib/onboarding/support_message.dart": [support_message],
    "apps/zangar_business/lib/shell/hub_figures.dart": [ui(1), ui(1)],  # one row is enough to read the total
    "apps/zangar_business/lib/shell/company_edit_screen.dart": [
        F(ONBOARDING, "Profile.tradeName"), F(ONBOARDING, "Profile.description"), F(ONBOARDING, "Profile.address")],
    "apps/zangar_business/lib/ui/complete_order_screen.dart": [
        F("booking/api/business/BusinessCompleteController.java", "BusinessComplete.reason")],
    "apps/zangar_business/lib/ui/decline_screen.dart": [at_most(F(BOOKING, "DeclineRequest.comment"))],
    "apps/zangar_business/lib/ui/dispute_composer.dart": [thread_body],
    "apps/zangar_business/lib/ui/dispute_detail_screen.dart": [thread_photos, F(BOOKING, "RequestThreadPhoto.sizeBytes")],
    "apps/zangar_business/lib/ui/estimate_edit_screen.dart": [
        F(JOB, "EstimateLineInput.title"), digits(F(JOB, "EstimateLineInput.qty")),
        digits(F(JOB, "EstimateLineInput.unitPriceTenge")), F(JOB, "ProposeEstimate.title"),
        F("jobs/application/WorkReportDtos.java", "ReviseEstimate.note")],
    "apps/zangar_business/lib/ui/master_comment_card.dart": [
        F("jobs/application/WorkReportDtos.java", "SetMasterComment.comment")],
    "apps/zangar_business/lib/ui/marketing_promo_screens.dart": [
        F("marketing/api/business/PartnerMarketingController.java", "PromoBody.perUserLimit")],
    "apps/zangar_business/lib/ui/open_dispute_screen.dart": [F("disputes/application/DisputeViews.java", "OpenDispute.description")],
    "apps/zangar_business/lib/ui/overview_screen.dart": [ui(1)],  # one row is enough to read the total
    "apps/zangar_business/lib/ui/payment_settings_screen.dart": [
        F("payments/api/business/BusinessPaymentSettingsController.java", "MethodInput.instructions")],
    "apps/zangar_business/lib/ui/payment_sheets.dart": [
        payment_reason, ui(9), F("payments/api/business/BusinessPaymentController.java", "ReturnInput.reason")],
    "apps/zangar_business/lib/ui/service_details_step.dart": [service_title, service_summary, master_name],
    "apps/zangar_business/lib/ui/service_edit_screen.dart": [service_title, service_summary, master_name],
    "apps/zangar_business/lib/ui/service_extras_card.dart": [F(OFFER, "AddonsInput.items"), F(OFFER, "AddonInput.title")],
    "apps/zangar_business/lib/ui/service_photos.dart": [F("catalog/application/ImageUploads.java", "ImageSpec.sizeBytes")],
    "apps/zangar_business/lib/ui/service_wizard.dart": [ui(10)],
    "apps/zangar_business/lib/ui/specialist_fields.dart": [
        F("specialists/application/SpecialistDtos.java", "InviteSpecialist.specialtyRu")],
    "apps/zangar_business/lib/ui/review_complaint_sheet.dart": [F("reviews/application/ControlReviewDtos.java", "ComplaintInput.comment")],
    "apps/zangar_business/lib/ui/specialist_form.dart": [
        F("specialists/application/SpecialistDtos.java", "UpdateSpecialist.name")],
    "apps/zangar_business/lib/ui/work_stages_card.dart": [
        J("jobs/infrastructure/WorkReportRepository.java", r"MAX_STAGES = (\d+)"),
        F("jobs/application/WorkReportDtos.java", "AddStage.title")],
    "apps/zangar_client/lib/payments/promo_code_card.dart": [F("marketing/api/client/MarketingConsumerController.java", "ApplyRequest.code")],
    "apps/zangar_client/lib/checkout/checkout_controller.dart": [
        F(BOOKING, "CreateBooking.note"), J("booking/application/client/CheckoutService.java", r"MAX_PROBLEM_PHOTOS = (\d+)")],
    "apps/zangar_client/lib/checkout/address_screen.dart": [F(BOOKING, "CreateBooking.addressComment")],
    "apps/zangar_client/lib/checkout/checkout_fields.dart": [F(BOOKING, "CreateBooking.apartment")],
    "apps/zangar_client/lib/checkout/photo_io.dart": [photo_bytes],
    "apps/zangar_client/lib/marketing/referral_screen.dart": [F("marketing/api/client/ClientReferralController.java", "AttachBody.code")],
    "apps/zangar_client/lib/disputes/thread_controller.dart": [thread_photos, thread_body],
    "apps/zangar_client/lib/orders/order_sheets.dart": [F(BOOKING, "CancelOrder.reason")],
    "apps/zangar_client/lib/orders/orders_controller.dart": [
        J("orders/application/client/ClientOrderService.java", r"MAX_PAGE = (\d+)")],
    "apps/zangar_client/lib/orders/review_controller.dart": [
        J("reviews/application/client/ClientReviewService.java", r"MAX_REVIEW_PHOTOS = (\d+)"),
        F("reviews/application/ReviewDtos.java", "SubmitReview.comment")],
    "apps/zangar_client/lib/payments/payment_methods_screen.dart": [
        F("payments/api/client/ClientPaymentMethodController.java", "CreateMethodInput.brand"), ui(4)],
    "apps/zangar_client/lib/payments/payment_returns.dart": [payment_reason],
    "apps/zangar_client/lib/search/search_screen.dart": [catalog_query],
    "apps/zangar_client/lib/shell/active_order_card.dart": [ui(1)],  # Home shows one active order
    "apps/zangar_client/lib/shell/address_book.dart": [J("addresses/application/AddressService.java", r"MAX_PER_USER = (\d+)")],
    "apps/zangar_client/lib/shell/address_form_screen.dart": [
        F("addresses/application/AddressModels.java", "AddressInput.label"),
        F("addresses/application/AddressModels.java", "AddressInput.street"),
        F("addresses/application/AddressModels.java", "AddressInput.apartment"),
        F("addresses/application/AddressModels.java", "AddressInput.entrance"),
        F("addresses/application/AddressModels.java", "AddressInput.floor"),
        F("addresses/application/AddressModels.java", "AddressInput.comment")],
    "apps/zangar_client/lib/shell/catalog_tab.dart": [catalog_query],
    "apps/zangar_client/lib/shell/restrictions.dart": [F("restrictions/application/RestrictionDtos.java", "NewAppeal.message")],
    "apps/zangar_client/lib/shell/support_center.dart": [support_message],
    "apps/zangar_client/lib/shell/user_profile.dart": [F("profile/api/client/ProfileController.java", "ProfileInput.displayName")],
    "apps/zangar_client/lib/ui/feedback_section.dart": [F("disputes/application/DisputeViews.java", "OpenDispute.description")],
    "apps/zangar_control/lib/beauty/beauty_block_dialog.dart": [
        lambda: int(re.search(r"subject\.length\(\) > (\d+)", (BEAUTY / BEAUTY_BLOCK).read_text()).group(1)),
        beauty(BEAUTY_BLOCK, "BlockRequest.reason")],
    "apps/zangar_control/lib/beauty/beauty_invite_dialog.dart": [
        beauty(BEAUTY_ADMINS, "InviteOperator.subject"), beauty(BEAUTY_ADMINS, "InviteOperator.displayName")],
    "apps/zangar_control/lib/beauty/beauty_kit.dart": [
        beauty("oversight/api/control/ModerationController.java", "Suspension.reason")],
    "apps/zangar_control/lib/beauty/beauty_salon_form.dart": [
        beauty(BEAUTY_CREATE, "PartnerCreate.name"),
        lambda: int(re.search(r"\{1,(\d+)\}", (BEAUTY / BEAUTY_CREATE).read_text()).group(1)) + 1,
        beauty(BEAUTY_CREATE, "PartnerCreate.addressText"), beauty(BEAUTY_CREATE, "PartnerCreate.timezone"),
        beauty(BEAUTY_CREATE, "PartnerCreate.memberSubject")],
    "apps/zangar_control/lib/home/home_models.dart": [
        J("home/domain/HomeRules.java", r"MAX_LIMIT = (\d+);"),
        F(HOME, "CollectionInput.titleRu"), F(HOME, "CollectionInput.serviceIds")],
    "apps/zangar_control/lib/home/home_offers.dart": [
        F(HOME, "OfferInput.subtitleRu"), F(HOME, "OfferInput.partnerAgreement"), F(HOME, "OfferInput.percent")],
    "apps/zangar_control/lib/applications/applications_screen.dart": [F(ONBOARDING, "Decision.reason")],
    "apps/zangar_control/lib/clients/client_link.dart": [page_limit],
    "apps/zangar_control/lib/shell/overview_data.dart": [ui(1)],
    # Today shows two overdue requests and seven events; the oldest specialist request is read one row at a time.
    "apps/zangar_control/lib/shell/overview_today_data.dart": [ui(2), ui(7), ui(1), ui(1)],
    "apps/zangar_control/lib/marketing/ops/content_api.dart": [
        marketing("ContentControlController", "ContentBody.name"),
        J("marketing/domain/ContentRules.java", r"MAX_TITLE = (\d+)"),
        J("marketing/domain/ContentRules.java", r"MAX_KEYWORDS = (\d+)")],
    "apps/zangar_control/lib/ui/admins/audit_view.dart": [
        J("operators/application/AuditLogService.java", r"v\.length\(\) > (\d+)")] * 2,
    "apps/zangar_control/lib/ui/admins/configuration_log_view.dart": [
        J("operators/application/AuditLogService.java", r"v\.length\(\) > (\d+)")],
    "apps/zangar_control/lib/ui/admins/invite_form.dart": [
        F("operators/application/AdminDtos.java", "InviteOperator.subject"),
        F("operators/application/AdminDtos.java", "InviteOperator.displayName")],
    "apps/zangar_control/lib/ui/admins/operator_dialogs.dart": [operator_reason] * 2,
    "apps/zangar_control/lib/ui/admins/operators_view.dart": [operator_query],
    "apps/zangar_control/lib/ui/analytics/analytics_reports_tab.dart": [
        at_most(J("analytics/application/ReportTemplateService.java", r"n\.length\(\) > (\d+)"))],
    "apps/zangar_control/lib/ui/catalog_category_form.dart": [category_title] * 3,
    "apps/zangar_control/lib/ui/client_card/client_dialogs.dart": [
        F("clients/api/control/ControlClientsController.java", "BlockRequest.reason"),
        F("clients/api/control/ControlClientsController.java", "BlockRequest.partyNote")],
    "apps/zangar_control/lib/ui/company_add_specialist.dart": [
        F("specialists/application/SpecialistDtos.java", "CreateSpecialist.name"),
        F("specialists/application/SpecialistDtos.java", "CreateSpecialist.memberSubject")],
    "apps/zangar_control/lib/ui/clients_screen.dart": [
        J("clients/api/control/ControlClientsController.java", r"raw\.length\(\) > (\d+)")],
    "apps/zangar_control/lib/ui/complaint_decision_dialog.dart": [
        F("reviews/application/ControlReviewDtos.java", "ComplaintDecision.resolution")],
    "apps/zangar_control/lib/ui/directory_screen.dart": [category_title] * 3,
    "apps/zangar_control/lib/ui/dispute_screen.dart": [dispute_resolution],
    "apps/zangar_control/lib/ui/dispute_screen_blocks.dart": [thread_body],
    "apps/zangar_control/lib/ui/geo/zone_editor_screen.dart": [F("geo/application/control/ControlGeoDtos.java", "ZoneInput.name"), ui(7)],
    "apps/zangar_control/lib/ui/geography_screen.dart": [F("geo/application/control/CityAdminModels.java", "CityInput.nameRu")],
    "apps/zangar_control/lib/ui/marketing/banner_form.dart": [
        F("catalog/application/ImageUploads.java", "ImageSpec.sizeBytes"),
        F(BANNER, "BannerInput.ctaRu"), F(BANNER, "BannerInput.titleRu"), F(BANNER, "BannerInput.subtitleRu")],
    "apps/zangar_control/lib/ui/marketing/ops/budget_forms.dart": [
        J("marketing/application/control/MarketingListingService.java", r"Math\.min\(Math\.max\(limit, 1\), (\d+)\)"),
        marketing("BudgetControlController", "BudgetBody.note"),
        marketing("BudgetControlController", "SpendBody.sourceNote")],
    "apps/zangar_control/lib/marketing/ops/campaigns_api.dart": [marketing("CampaignControlController", "CampaignBody.name")],
    "apps/zangar_control/lib/marketing/ops/rule_fields.dart": [
        lambda: java("marketing/domain/SegmentRule.java", r"MAX_CONDITIONS = (\d+)")],
    "apps/zangar_control/lib/ui/marketing/ops/automation_form.dart": [
        marketing("AutomationControlController", "CreateBody.name"),
        J("marketing/application/AutomationDefinitions.java", r"taskTitle\(\)\.length\(\) > (\d+)")],
    "apps/zangar_control/lib/ui/marketing/ops/campaign_form.dart": [
        marketing("CampaignControlController", "CampaignBody.landingDeepLink")],
    "apps/zangar_control/lib/ui/marketing/ops/link_form.dart": [
        deep_link(r"\^\[a-z0-9\]\[a-z0-9-\]\{2,(\d+)\}", 1), deep_link(r"\^\[A-Za-z0-9_-\]\{1,(\d+)\}"),
        *[deep_link(r'SLUG = "\^\[a-z0-9\]\[a-z0-9_-\]\{0,(\d+)\}', 1)] * 4],
    "apps/zangar_control/lib/ui/marketing/ops/segment_form.dart": [
        marketing("SegmentControlController", "SegmentBody.name")],
    "apps/zangar_control/lib/ui/marketing/ops/content_links_fields.dart": [
        J("marketing/application/control/MarketingListingService.java", r"Math\.min\(Math\.max\(limit, 1\), (\d+)\)")],
    "apps/zangar_control/lib/ui/marketing/ops/market_forms.dart": [
        marketing("MarketIntelligenceControlController", "CompetitorBody.name"),
        marketing("MarketIntelligenceControlController", "CompetitorBody.websiteUrl"),
        marketing("MarketIntelligenceControlController", "CompetitorBody.note"),
        observation("title"), observation("body"), observation("sourceUrl")],
    "apps/zangar_control/lib/ui/marketing/ops/ops_dialogs.dart": [marketing("EmergencyStopController", "ReasonBody.reason")],
    "apps/zangar_control/lib/ui/marketing/ops/partner_form.dart": [
        lead("organisationName"), lead("contactName"),
        J(f"{MARKETING}PartnerLeadControlController.java", r"\{7,(\d+)\}"), lead("contactEmail"), lead("consentNote"),
        lead("nextAction")],
    "apps/zangar_control/lib/ui/marketing/promo_form.dart": [F("marketing/api/control/PromoControlController.java", "PromoBody.code")],
    "apps/zangar_control/lib/ui/onboarding_screen.dart": [
        F("partners/application/PartnerDtos.java", "CreatePartner.name"),
        F("partners/application/PartnerDtos.java", "CreatePartner.memberSubject"),
        F("specialists/application/SpecialistDtos.java", "CreateSpecialist.name"),
        F("specialists/application/SpecialistDtos.java", "CreateSpecialist.memberSubject")],
    "apps/zangar_control/lib/ui/ops/dispute_decision_form.dart": [dispute_resolution],
    "apps/zangar_control/lib/ui/ops/ops_parts.dart": [query],
    "apps/zangar_control/lib/ui/ops/refund_dialog.dart": [finance_reason],
    "apps/zangar_control/lib/ui/ops/return_action_dialog.dart": [finance_reason],
    "apps/zangar_control/lib/ui/order_action_dialogs.dart": [
        F("orders/api/control/ControlOrderActionsController.java", "CancelBody.reason")],
    "apps/zangar_control/lib/ui/order_communications_tab.dart": [
        F("orders/api/control/ControlOrderActionsController.java", "NoteBody.body")],
    "apps/zangar_control/lib/ui/orders_paged_view.dart": [query],
    "apps/zangar_control/lib/ui/orders_problem_views.dart": [
        F("orders/api/control/ControlOrderActionsController.java", "NoteBody.body")],
    "apps/zangar_control/lib/ui/moderation_return_dialog.dart": [F(ONBOARDING, "Decision.reason")],
    "apps/zangar_control/lib/ui/moderation_specialist_record.dart": [
        F("specialists/application/ControlSpecialistDtos.java", "DecisionInput.reason")],
    "apps/zangar_control/lib/ui/moderation_specialist_view.dart": [query],
    "apps/zangar_control/lib/ui/review_complaints_view.dart": [query],
    "apps/zangar_control/lib/ui/restrictions/restrict_dialog.dart": [
        F("clients/api/control/ControlClientsController.java", "BlockRequest.partyNote")],
    "apps/zangar_control/lib/ui/review_replies_section.dart": [F("reviews/application/ControlReviewDtos.java", "ReplyInput.body")],
    "apps/zangar_control/lib/ui/review_toolbar.dart": [
        J("reviews/application/control/ReviewModerationService.java", r"q\.length\(\) > (\d+)")],
    "apps/zangar_control/lib/ui/security_trust/trust_dialog.dart": [F(TRUST, "CreateIncident.reason")],
    "apps/zangar_control/lib/ui/security_trust/trust_event_filters.dart": [query],
    "apps/zangar_control/lib/ui/security_trust/trust_incident_create.dart": [F(TRUST, "CreateIncident.title")],
    "apps/zangar_control/lib/ui/security_trust/trust_policies.dart": [
        F(POLICY, "DraftPolicy.title"), F(POLICY, "DraftPolicy.body")],
    "apps/zangar_control/lib/ui/security_trust/trust_rules.dart": [
        digits(J("trust/application/FraudService.java", r"req\.windowMinutes\(\) > ([\d_]+)"))],
    "apps/zangar_control/lib/ui/security_trust/trust_section.dart": [
        J("operators/api/control/AdminsController.java", r"limit > (\d+)")],
    "apps/zangar_control/lib/ui/security_trust/verification_view.dart": [query],
    "apps/zangar_control/lib/ui/service_editor/service_attributes.dart": [
        lambda: java(EDITOR, r"\[a-z0-9_\]\{1,(\d+)\}") + 1,
        F(EDITOR, "AttributeInput.value")],
    "apps/zangar_control/lib/ui/service_editor/service_editor_screen.dart": [
        F(EDITOR, "ServiceInput.title"), F(EDITOR, "ServiceInput.summary"), F(EDITOR, "ServiceInput.titleKk"),
        F(EDITOR, "ServiceInput.titleEn"), F(EDITOR, "ServiceInput.summaryKk"), F(EDITOR, "ServiceInput.summaryEn")],
    "apps/zangar_control/lib/ui/settings/maintenance_screen.dart": [
        J("settings/application/MaintenanceService.java", r"m\.length\(\) > (\d+)")],
    # Digits typed into a number field; the value ranges are checked by the screen and by the server.
    "apps/zangar_control/lib/ui/settings/order_policy_screen.dart": [ui(4)],
    "apps/zangar_control/lib/ui/specialist_accounts_screen.dart": [subject],
    "apps/zangar_control/lib/ui/specialist_history.dart": [history_query],
    "apps/zangar_control/lib/ui/specialist_profile.dart": [subject],
    "apps/zangar_control/lib/ui/specialist_profile_extra.dart": [
        F("specialists/application/ControlSpecialistProfileDtos.java", "ProfileInput.specialtyRu"),
        F("specialists/application/ControlSpecialistProfileDtos.java", "ProfileInput.name"), ui(2)],
    "apps/zangar_control/lib/ui/specialist_requests_view.dart": [query],
    "apps/zangar_control/lib/ui/specialist_services_view.dart": [query],
    "apps/zangar_control/lib/ui/support_reply_screen.dart": [support_reply],
    "apps/zangar_pro/lib/beauty/invite.dart": [beauty("partner/application/InviteAccept.java", "InviteAccept.code")],
    # The income screen asks one payment per order, so it reads only this many of the newest.
    "apps/zangar_pro/lib/ui/income_screen.dart": [ui(40)],
    "apps/zangar_pro/lib/jobs/estimate_line.dart": [
        F(JOB, "EstimateLineInput.qty"), F(JOB, "EstimateLineInput.unitPriceTenge"), F(JOB, "ProposeEstimate.amountTenge")],
    "apps/zangar_pro/lib/jobs/photo_io.dart": [
        F(JOB, "RequestPhoto.sizeBytes"), J("jobs/application/WorkPhotoService.java", r"MAX_PHOTOS_PER_JOB = (\d+)")],
    "apps/zangar_pro/lib/ui/estimate_editor_screen.dart": [F(JOB, "ProposeEstimate.title"), at_most(F(JOB, "ProposeEstimate.note"))],
    "apps/zangar_pro/lib/ui/estimate_line_screen.dart": [F(JOB, "EstimateLineInput.title")],
    "apps/zangar_pro/lib/ui/job_decline_screen.dart": [F(BOOKING, "ProDeclineRequest.comment")],
    "apps/zangar_pro/lib/ui/job_problem_screen.dart": [
        at_most(F("support/api/pro/ProSupportController.java", "ProblemReportInput.comment"))],
    "apps/zangar_pro/lib/ui/job_reschedule_screen.dart": [
        at_most(F("support/api/pro/ProSupportController.java", "RescheduleRequestInput.reason"))],
    "apps/zangar_pro/lib/ui/support_create_screen.dart": [support_message],
    "apps/zangar_pro/lib/ui/thread_view.dart": [thread_body],
    "packages/zangar_chat/lib/src/state/chat_controller.dart": [F("orderchat/application/ChatViews.java", "NewMessage.body")],
    "packages/zangar_design/lib/src/checkout/address_fields.dart": [
        F(BOOKING, "CreateBooking.apartment"), F(BOOKING, "CreateBooking.addressComment")],
    # At most this many pages of the specialist's appointments are followed.
    "packages/zangar_beauty_api/lib/src/pro_api.dart": [ui(10)],
    "apps/zangar_client/lib/beauty/appointment_actions.dart": [beauty(BEAUTY_VISIT, "CancelRequest.reason")],
    "apps/zangar_client/lib/beauty/booking_draft.dart": [
        lambda: int(re.search(r"MAX_SERVICES = (\d+)", (BEAUTY / "appointment/domain/CreateAppointment.java").read_text()).group(1))],
    "apps/zangar_client/lib/beauty/invite_screen.dart": [beauty("partner/application/InviteAccept.java", "InviteAccept.code")],
    "apps/zangar_client/lib/beauty/review_screen.dart": [beauty(BEAUTY_VISIT, "ReviewWrite.comment")],
    "apps/zangar_client/lib/beauty/promo_box.dart": [beauty(BEAUTY_PROMO, "CodeWrite.code")],
    "apps/zangar_business/lib/beauty/promo/promo_form.dart": [
        beauty("promo/api/business/BusinessPromoController.java", "PromoCodeWrite.code")],
}

# Control counts a list that is as long as the server's cap as "at least that many".
CAPS = {
    "orders": J("booking/application/control/ControlBookingService.java", r"controlOrders\(status, specialistId, (\d+)\)"),
    "disputes": J("disputes/infrastructure/DisputeRepository.java", r"status = 'open' ORDER BY created_at, id LIMIT (\d+)"),
    "support": J("support/infrastructure/ControlSupportRepository.java", r"s\.created_at DESC, s\.id DESC LIMIT (\d+)"),
    "reviews": J("reviews/application/control/ReviewModerationService.java", r"limit > (\d+)"),
    "clients": J("booking/infrastructure/ControlQueries.java", r"max\(b\.created_at\) DESC LIMIT (\d+)"),
    "partners": J("partners/infrastructure/PartnerRepository.java", r"p\.id DESC LIMIT (\d+)"),
}


def literals(source):
    values = []
    for line in source.splitlines():
        if not line.strip().startswith("//"):
            for match in LITERAL.finditer(line):
                value = 1
                for factor in match.group(1).split("*"):
                    value *= int(factor)
                values.append(value)
    return values


class ClientServerLimitsTest(unittest.TestCase):
    def test_every_app_literal_is_mapped(self):
        found = {str(p.relative_to(ROOT)) for base in ("apps", "packages")
                 for p in ROOT.glob(f"{base}/*/lib/**/*.dart") if literals(p.read_text())}
        self.assertEqual(sorted(APPS), sorted(found))

    def test_app_limits_are_the_server_limits(self):
        for path, rules in APPS.items():
            values = literals((ROOT / path).read_text())
            with self.subTest(path):
                self.assertEqual(len(rules), len(values), f"limits in {path}: {values}")
                for index, (value, rule) in enumerate(zip(values, rules)):
                    kind, expected = rule if isinstance(rule, tuple) else ("same", rule)
                    if kind == "ui":
                        self.assertEqual(expected, value, f"{path} #{index}")
                    elif kind == "at_most":
                        self.assertLessEqual(value, expected(), f"{path} #{index}")
                    else:
                        self.assertEqual(expected(), value, f"{path} #{index}")

    def test_control_list_caps(self):
        source = (ROOT / "apps/zangar_control/lib/net/server_caps.dart").read_text()
        declared = {k: int(v) for k, v in re.findall(r"static const (\w+) = (\d+);", source)}
        self.assertEqual({k: rule() for k, rule in CAPS.items()}, declared)


if __name__ == "__main__":
    unittest.main()
