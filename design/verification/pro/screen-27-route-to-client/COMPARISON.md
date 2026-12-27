# Screen 27
Reference `WhatsApp Image 2026-12-12 at 22.22.32 (3).jpeg`; headless 450x800 render (not device/DEV). One compare round, no code change: DESIGN_LOCAL_VERIFIED (re-audit), not VISUAL_VERIFIED.
Capture shows the same JobMapScreen as 26, so the ref-27 layout (map on top, one card with address/route/comment rows and Начать маршрут) is NOT matched: the card is split into separate blocks and the CTA reads Построить маршрут. Real gap, deferred to a dedicated pass; status stays AUDITED. Route time shown is an estimate only.

Resolution: refs 26 and 27 are alternative layouts of the same screen (JobMapScreen). Per AGENTS.md the first variant (26) wins; 27 is MERGED_INTO_26 and the deltas above are kept deviations, not a defect.
