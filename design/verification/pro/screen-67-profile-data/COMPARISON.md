# Screen 67 - Personal data
Round 1 audit (capture pro67 compared, not individually inspected this round). Editing of personal data is limited by the API; no change made. Status stays AUDITED.

# Inspected (round 1b)
Reference is an edit form (avatar with camera, Имя/Фамилия/Отчество, phone, email, birth date, city, Сохранить/Отмена). App is read-only: master account and company, with the copy that the company maintains personal data. Pro has no profile-edit API and the company owns the data (rule: no fake controls), so the form stays absent; the first-header variant and edit/avatar upload are recorded deviations. Status stays AUDITED.

## Round 2 (fidelity pass, headless 512x768 light; dark/320 checked via shell + layout tests)
Round 2. Before/after: compare-round2-*.png. Delta (blocker, chrome): plain AppBar vs emerald band with centered title and rounded white sheet - fixed via shared ProfileGreenScaffold (profile_green_scaffold.dart, back arrow, 20 sp Manrope title, 24 dp top radius sheet). Kept deviations: reference edit form (surname, patronymic, phone, email, birthday, city, photo upload, Сохранить/Отмена) has no Pro contract fields - read-only name+company only; title Мои данные vs Редактирование личных данных (no editing exists); avatar is initials not photo. Dark/320: no overflow.

## Round 3 (2026-12-24, evidence compare-round3.png: reference | capture | overlay)
Re-captured and compared again; no code change.
Verdict: NOT passed: the mock is an edit form (photo, surname, patronymic, phone, e-mail, birth date, city, Save/Cancel); Pro has no profile-edit API, the company owns the record.
