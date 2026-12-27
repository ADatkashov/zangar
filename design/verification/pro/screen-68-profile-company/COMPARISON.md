# Screen 68 - Company information
Round 1 compare image stored (capture pro68), not individually inspected this round; read-only company data from /pro/me. Status stays AUDITED.

# Inspected (round 1b)
Reference: company card (logo, name, type, Подключена), rows name/BIN/legal address/phone/email with chevrons and Редактировать информацию. App: company card with name and "Компания подключена" plus the name row and a note that requisites are not edited in the master app. The API gives the company name only (no BIN, address, phone, email) and the master cannot edit it, so those rows and the edit button are absent. Status stays AUDITED (API-bound).

## Round 2 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 2. Before/after: compare-round2-*.png. Delta (blocker, chrome): plain AppBar -> emerald band + rounded sheet (ProfileGreenScaffold). Remaining: reference BIN/address/phone/email rows and Редактировать button need fields/edit API not in /pro/me (only name and connection state) - honest absence kept; hero illustration/house logo not in design system assets.

## Round 3 (2026-12-24, evidence compare-round3.png: reference | capture | overlay)
Fixed: house mark, «Подключена» pill text, decorative skyline.
Verdict: NOT passed: company type, BIN, legal address, phone, e-mail rows and «Редактировать информацию» have no contract/edit API.
