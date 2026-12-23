# Screen 69 - My specialization
Round 1 compare image stored (capture pro69), not individually inspected this round; read-only. Status stays AUDITED.

# Inspected (round 1b)
Reference: specialization card with Изменить, service category chips, skills chips, experience, qualification, about me, Сохранить. App: specialization card, experience, verification and a note that the company sets specialization (view only). The API exposes specialization title, experience and verification status only; categories, skills, qualification and about-me are absent from the contract and editing is a company action. Status stays AUDITED (API-bound).

## Round 2 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 2. Before/after: compare-round2-*.png. Delta (blocker, chrome): plain AppBar -> emerald band + rounded sheet. Remaining by API: categories, skills, qualification, about-me, Изменить/Редактировать and Сохранить have no contract fields (specialty line, experience years, verification only) - not faked; the company-managed note is the honest replacement.
