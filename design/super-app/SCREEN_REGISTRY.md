# ZANGAR Super App — Stitch screen registry

Stitch project: `ZANGAR — Super App (Platform Design)`, id `10951278353243295762` (private). https://stitch.withgoogle.com/projects/10951278353243295762
Design systems: light `assets/4374796440215869209`, dark `assets/7839798133375906054` ("ZANGAR Platform Dark", seed #3730A3, primary override #A5B4FC, neutral #14151A). Light: "ZANGAR Platform" (primary #3730A3, neutral #FAF7F2, secondary #2B2D33, Manrope/Inter, radius 12 requested; Stitch generates ROUND_EIGHT — known quirk, same as Home Services project).
Existing Home Services projects (`1020489410004847614`, `16529255032409221974`) and all KUNDE projects are untouched.
Rule: ids come from each generate response (`list_screens` is unreliable); record immediately.

| ID | Screen | Edition | Stitch screen id | Status |
|---|---|---|---|---|
| SH-001 | Главная (Super App home) | Launch | 176eda735830472b8f9e7efb806b3094 | generated, not yet reviewed |
| SH-002 | Сервисы (catalog) | Launch | 86f24f204cd74073b23d288a93f5ca42 | generated, not yet reviewed |
| SH-003 | Заказы (unified orders) | Launch | 88cb26d5d69a4945bdd758b3aa4c47ce | generated, not yet reviewed |
| SH-004 | Профиль | Launch | 8ace1f08d86a4ab1bbbcafc71d7b84aa | generated, not yet reviewed |
| SH-005 | Онбординг 1/3 | Launch | 243a6d6b03e849ce94b3df29fba98fb0 | generated, not yet reviewed |
| FV-001 | Главная, несколько сервисов + Maps | Future Vision (concept) | 678f07193a3a4ff8b1c91ea0277e36ce | generated, not yet reviewed |
| HS-M01 | Домашние услуги: главная модуля (с «Выйти в ZANGAR») | Launch | 3618eb49addf46c6ad59cdb33f65f18a | generated, not yet reviewed |
| AUTH-001 | Вход по номеру телефона (общий для платформы) | Launch | af3fa85c97174628a298018dab0cf803 | generated, not yet reviewed |
| PRO-S01 | ZANGAR Pro: «Сегодня» (сервис-независимый, чип «Домашние услуги» + «Подключить сервис») | Launch | 501606fc074040af8ac460eb216498d2 | generated, not yet reviewed |
| CTRL-S01 | ZANGAR Control: «Обзор» всей экосистемы (desktop; не-MVP разделы «Скоро») | Launch | 7b82e6de590e4db0a9c79cbb43f67aa9 | generated, not yet reviewed |
| BIZ-S01 | ZANGAR Business: «Обзор» (сервис-независимый, чип «Домашние услуги», «Подключить сервис») | Launch | 489d4c2e73764f96b49546472b6c5d86 | generated, not yet reviewed |
| DS-001 | Лист компонентов (кнопки, поля, плитки, карточка заказа, статусы, состояния, bottom sheet, диалог), Light | Platform DS | 059204b0a6884e03a3d0dbe08dbcda15 | generated, not yet reviewed |
| SH-001 v2 | Главная, чипы «Быстрые действия» исправлены (v1 `176eda73…` superseded: чип «Поддержка» обрезан) | Launch | 2404bda508ab426f92aaa04ba491c5a2 | edit, not yet re-inspected |
| SH-001D | Главная — DARK | Launch dark | 36946cfdc1a7419db06b1cf5b24312cb | generated |
| SH-002D | Сервисы — DARK | Launch dark | b58b9c8497014e848e18395f31c4a363 | generated |
| SH-003D | Заказы — DARK | Launch dark | edd1ac3fc06142eba310210c41a056e5 | generated |
| SH-004D | Профиль — DARK | Launch dark | cd2f456c0c4445b68c1ac4e930d40db9 | generated |
| SH-002 v2 | Сервисы, единая верхняя панель (v1 `86f24f20…` без панели) | Launch light | c65f4ffa49a048a2847626dc8c6e37e3 | edit, VISUALLY CHECKED (top bar unified; minor residuals in REVIEW.md) |
| SH-003 v2 | Заказы, единая верхняя панель (v1 `88cb26d5…`) | Launch light | 69944f986f9b46f195efef16f533dcda | edit, VISUALLY CHECKED (top bar unified; minor residuals in REVIEW.md) |
| SH-004 v2 | Профиль, единая верхняя панель (v1 `8ace1f08…`) | Launch light | fd4de4dea6554cd4bdff49201b558d57 | edit, VISUALLY CHECKED (top bar unified; minor residuals in REVIEW.md) |
| SH-002D v2 | Сервисы DARK, единая панель (v1 `b58b9c84…`) | Launch dark | 14a0ab9876854b3d9fab971608f1853f | edit, VISUALLY CHECKED (top bar unified; minor residuals in REVIEW.md) |
| SH-003D v2 | Заказы DARK, единая панель (v1 `edd1ac3f…`) | Launch dark | be234765efa6409fa98f20ea941611ec | edit, VISUALLY CHECKED (top bar unified; minor residuals in REVIEW.md) |
| SH-004D v2 | Профиль DARK, единая панель (v1 `cd2f456c…`) | Launch dark | d132d65b1ede4723aad2971e5c74de8a | edit, VISUALLY CHECKED (top bar unified; minor residuals in REVIEW.md) |
| HS-M01 v2 | Модуль «Домашние услуги», панель по стандарту (v1 `3618eb49…`) | Launch light | 9b9755050fb840b78515bc4cecea4bb2 (png 33becf55c9ce4bfba75997a16d1e035a) | edit, VISUALLY CHECKED, fix confirmed |
| BIZ-S01 v2 | Business, заголовок и выбор организации в одну строку (v1 `489d4c2e…`) | Launch light | d06ea0d9e00b402db757a441db6ebe43 (png ca3778b4254341ffbb4bea9e96ef512b) | edit, VISUALLY CHECKED, fix confirmed |
| CTRL-S01 v2 | Control, «Скоро» у Споров/Заказов, журнал действий (v1 `7b82e6de…`) | Launch light desktop | 0735ee0046ad4dd6b31442576e6ab908 (png a4073c964b0a43798d5e8c08cdf9445d) | edit, VISUALLY CHECKED, fix confirmed |
| AUTH-002 | Код из SMS | Launch light | 2ba67f6cd60e4060a3036af1af0cd47a (png e1ca59af899749efb729c119cac80a72) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-006 | Поиск | Launch light | 46b353bfd28642c5a79f22883d90750a (png e4faddc4e1bf463e85819756be698557) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-007 | Уведомления | Launch light | c7057a1c56d0479d9d796fca04131618 (png 23409c90ef344e638e15939d4e12a25f) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-008 | Мои адреса | Launch light | b8a9090683ce42b292aa78d740f04a44 (png 5c583fa88e4346de9b09bb005f1ecd14) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-009 | Настройки | Launch light | 38003dc7ba094e2ba10dd497c9d8574d (png 19790f525cb340328113f759eea4cf4f) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-010 | Поддержка | Launch light | e167a3c97a734917bf9d0f35ab8e138c (png 52f518a45dfd46a293210d6fc2741fc7) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-006 v2 | Поиск, плейсхолдер «Поиск по ZANGAR» (v1 `46b353bf…`) | Launch light | 24311a25b1ea414689fc2ae370e3799d (png 2694e3fd05c748259ea8fba8fc6b85a6) | edit, VISUALLY CHECKED, fix confirmed |
| SH-009 v2 | Настройки, заголовок слева (v1 `38003dc7…`) | Launch light | 3c1229639e1f423a90857dad3a10d426 (png 6baf1e5443184876aa24b57f87d3a7ca) | edit, VISUALLY CHECKED, fix confirmed |
| SH-010 v2 | Поддержка без неподтверждённых обещаний (v1 `e167a3c9…`) | Launch light | d1bd02eef99a4ce4b3c9087c4492360d (png deee3758fb0f4ad08d6cf2c3c196e661) | edit, VISUALLY CHECKED, fix confirmed |
| CTRL-S01 v3 | Control, противоречия споров устранены (v2 `0735ee00…`) | Launch light desktop | 099b39e3b2994f1cbb5fb8ea0664df55 (png 5e7e6bf30c3749d8ac77cd38ea1d1efb) | edit, VISUALLY CHECKED, fix confirmed |
| AUTH-002 v2 | Код из SMS, состояния повторной отправки (v1 `2ba67f6c…`) | Launch light | 1b3697d1239d4aebac0c73b52f3393c5 (png 47b390a2e6fb4859afa033c80486c72f) | edit, VISUALLY CHECKED, fix confirmed |
| AUTH-002D | Код из SMS DARK | Launch dark | 1cac1f040daf4c498f07e2cdfb72e2fb (png 4f0c8ace5fc74b12b4d2227131d54f8b) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-006D | Поиск DARK | Launch dark | ef7e6a3c1c084b7dac0a18b7cb01b6c1 (png 7c0abfe845d0423fb7b93a46cddc9de1) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-007D | Уведомления DARK | Launch dark | 27a0438e8b434b0e9839c04323b5795c (png 3534658fea524561b146bd0a07391fc9) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-007 v2 | Уведомления (light), без обрезки, заголовок слева (v1 `c7057a1c…` superseded; in-place edit_screens не сохранил HTML) | Launch light (feed отсутствует в API → фактически Future Vision) | d63742dc8ac74808aca59fb64480d85f (png 2fb0779e22014652bb9a9ffcc9c6588b) | generated, VISUALLY CHECKED |
| SH-007D v2 | Уведомления (dark), заголовок слева, без обрезки (v1 `27a0438e…` superseded) | Launch dark (feed отсутствует в API → Future Vision) | 6fff5f34bb554745bb6c2530c610ea4f (png a766106dd4d14f5598266462362c612c) | generated, VISUALLY CHECKED |
| SH-008D | Мои адреса DARK | Launch dark | da8d426896764832a584da416a1db96e (png 8c354cc1f83747bb8cc6f1399d307500) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-008D v2 | Мои адреса (dark), адрес без обрезки (v1 `da8d4268…` superseded) | Launch dark (сохранённых адресов нет в API → Future Vision) | e5223af5f66c40d58774cf0d24324e5a (png 18220a7820d64265b116458766358803) | generated, VISUALLY CHECKED |
| SH-009D | Настройки DARK | Launch dark | 69473e3a9dd34d78b53af373bfa1b086 (png f0a7e7f7b4ba4247b1d79a29a262da4c) | generated, VISUALLY CHECKED (see REVIEW.md) |
| SH-010D | Поддержка DARK | Launch dark | 3196b82148fe4bdba64474f9b1bae016 (png cfc1a4f8d6544363ae7168922c3a13b7) | generated, VISUALLY CHECKED (see REVIEW.md) |
| HS-C01 | Заказ (деталь клиента: статусы, смета) | Launch light | e0363686bd8f46f2bb0f51393eeed3a9 (png 0195582888724247b19e12adaeb71ccc) | v1 superseded (header off-standard); see HS-C01 v2 |
| HS-C01 v2 | Заказ, стандартная верхняя панель модуля | Launch light | d95f3df7dd744a6e8d57748a8407abbb (png 3faa39a236c24a4c9d7dfdc512dc4485) | edit, VISUALLY CHECKED, fix confirmed |
| HS-C02 | Завершение заказа (фото до/после, отзыв) | Launch light | e2dc0f8370f8483a90d996bf58c77894 (png 4eff8111340447aba10c1222dfde2646) | v1 superseded (implied customer photo upload); see HS-C02 v2 |
| HS-C02 v2 | Завершение заказа, фото только от мастера | Launch light | afff13bf959743468a96a92cdd56aee6 (png 94dbc1965e254047bc09209164f32c9a) | edit, VISUALLY CHECKED, fix confirmed |
| HS-C03 | Сообщить о проблеме (спор) | Launch light | 9545d804f4aa43f4970c0db035ea7fed (png 289522bb3e9345f795842fadee207926) | generated, VISUALLY CHECKED |
| CTRL-S02 | Control: Споры (список открытых + закрытие resolved/rejected) | Launch light desktop | d9ee5cc17100435fa143919352e1fce6 (png 9269021299ca4ec29b71ed82b2afbdfd) | v1 opened: «Статус» column clipped -> v2 |
| CTRL-S02 v2 | Control: Споры, колонка «Статус» добавлена | Launch light desktop | 2c0fedaf01964563b1858f17135c0e5c (png 3650c455c6f046d08cb998aaee399e77) | edit, VISUALLY CHECKED, fix confirmed (5 columns visible) |
| CTRL-S01 v4 | Control: Обзор без «скоро», споры активны | Launch light desktop | 993b2ec412ca48478de98c6de31a62bb (png 1e3b7289545d4c90ac34bffab81bf397) | opened: «скоро» removed, but greyed unsupported nav items -> v5 |
| CTRL-S01 v5 | Control: Обзор, только реальные разделы (Обзор, Партнёры, Специалисты, События заказов, Споры); числа в KPI — демонстрационные | Launch light desktop | bac6214e424d461b9743e5c58ac35c6e (png 9541b71239ba47f88b0833b163c12050) | edit, VISUALLY CHECKED, fix confirmed |
| CTRL-S02D | Control: Споры, dark | Launch dark desktop | 5fdd14bcad7d4e6eae8ccc4de79d2134 (png c0c58e093d66464bb46fa2abf8a66a2f) | generated, VISUALLY CHECKED (matches light; status pills tight to table edge) |
| HS-C01D | Заказ, dark | Launch dark | 158cd0ae408d41abaf440dd1d3a9a6f5 (png d076966ecea84a00b02045d804d93eb1) | generated, VISUALLY CHECKED, matches light v2 |
| HS-C02D | Завершение заказа, dark | Launch dark | cc660ac3439743f0881d8c9365b0fa71 (png bae8c56d7ed24fc5b79f1804b25d5151) | generated, VISUALLY CHECKED |
| HS-C03D | Сообщить о проблеме, dark | Launch dark | bd2c478828774b54a083b2215d2669dc (png 98ae39f435a84bf980ca57aa300c97d4) | generated, VISUALLY CHECKED |
| CTRL-S01D | Control: Обзор v5, dark | Launch dark desktop | 43f3c5951aa840a5ad5054fa7803930e (png dab77c6afdb94074b00fc778550c8f9e) | generated, VISUALLY CHECKED, matches light v5 |
| SH-011 | Splash | Launch light | 4fd9df02382c4dd3b6c5c4f980b55aea (png 3a680e71e4644830836a2ee160cf61aa) | generated; HTML source read (Z mark, wordmark, progress bar, no other text); PNG NOT viewed |
| SH-012 | Онбординг 1 из 3 | Launch light | b28a31b3279b4bc287a15101a5d98300 (png 6ab4b1a06e274d1b8af7610f7a92bfb6) | v1 opened: invented service labels on tiles -> superseded by SH-012 v2 (in-place edit left a stale screenshot, so not trusted) |
| SH-012 v2 | Онбординг 1 из 3, плитки только с иконками | Launch light | c55db47c8ffb4cdcbe1be80c635e3cc0 (png 26af0e6ad0d24bef86e231e14e26d137) | generated, VISUALLY CHECKED |
| SH-014 | Онбординг 2 из 3 (статус заказа) | Launch light | 2dbfa42c37464b4293d7a0c38e971b84 (png 903628f83a6e4eaaa30c215482a58ebe) | generated, VISUALLY CHECKED (illustration size/position differs slightly between steps 1-3) |
| SH-015 | Онбординг 3 из 3 (подтвердить и оценить) | Launch light | 8f47ad55011f4701acd1829ffa4f99cc (png ffa4e7c34dce4d1db8562ae2afc9e4c8) | generated, VISUALLY CHECKED (illustration size/position differs slightly between steps 1-3) |
| SH-016 | Ошибка сервера | Launch light | 3e4f297d606747f3af5deebb64b49b66 (png 26a9fa81c6074e19b1418dc7478b19fa) | generated, VISUALLY CHECKED |
| SH-017 | Заказы: загрузка (skeleton) | Launch light | de15d1de42c54c35a4ac627d65585dbc (png fb09376f45b74eef8576c1ea2664935a) | generated, VISUALLY CHECKED |
| SH-018 | Повторное подключение | Launch light | b02521c69a924fa0bdb94f32f016989f (png cc0de63030ce4fc9bdde7f5218c499dd) | generated, VISUALLY CHECKED |
| SH-016D | Ошибка сервера (dark) | Launch dark | 0226468444434dbba2f0fedd483a999a (png 5abdc3cd597747f3a3f2a73bcefb8586) | generated, VISUALLY CHECKED |
| SH-017D | Заказы: загрузка (dark) | Launch dark | 12b227a6fc024081afb32bbc48d2af3d (png 53381b8cef974bf387c670d5d56f4742) | generated, VISUALLY CHECKED |
| SH-018D | Повторное подключение (dark) | Launch dark | 16c850acd6ce42aab4c32abb5aa90d01 (png e1c7a008bd5046b8bffbd115d45d8b48) | generated, VISUALLY CHECKED |
| SH-001 v2 | Главная v2 — ОТКЛОНЕНА: «Гарантия на работы 30 дней» (выдумана), «Проверьте электрику перед зимой», поиск, быстрые действия без API | — | 2404bda508ab426f92aaa04ba491c5a2 (png 8cf601f44b65403498898def11399461) | opened, REJECTED (invented guarantee/promo) |
| SH-001 v3 | Главная (Launch): сервис «Домашние услуги» + активный заказ, без поиска/промо | Launch light | 64ce14cef1984f60b838eea72c45c715 (png 2f6297f3d320429c98f485befcddf0c1) | VISUALLY CHECKED |
| SH-001D v3 | Главная (Launch) dark | Launch dark | 762d1a024e2441159abb69b27ee40ac3 (png b66478021207494783f525e529c5d86e) | superseded by v4 (marketing subtitle «Проверенные мастера рядом», chevron) |
| SH-001D v4 | Главная (Launch) dark, без подзаголовка | Launch dark | e217faf6eed64e6cb2f6e3375ad15c47 (png 1a1d3ba443224e5a89388bd3fc6e3833) | VISUALLY CHECKED |
| PRO-J01 | Pro: Задания (список, статусы) | Launch light | d35920a23ff8457082fd93f330e0e3ce (png 4e9efe58d82f46f19d3a661034ea80f7) | generated, VISUALLY CHECKED |
| PRO-J02 | Pro: Задание — новое (Принять / Отклонить) | Launch light | bb58ff4e06cd485cb41af3f25dda3d42 (png 3a9880130f7c4dfe95708cd71b629a76) | superseded by v2 ("звоните по телефону" implies phone) |
| PRO-J02 v2 | Pro: Задание — новое | Launch light | bb30d700d685476d8afe1ea1a0c48cdd (png b49c6b55c55f4141a50e64f72ef8ca50) | VISUALLY CHECKED |
| PRO-J03 | Pro: Задание — в работе (этапы, цена, фото, Завершить) | Launch light | b1ccf043667f47caaef420e20a19d0a5 (png 64c4e5a0045643fb921a16af28c3f8b3) | VISUALLY CHECKED |
| PRO-J04 | Pro: Предложить цену (estimate / extra) | Launch light | 0b80490b9404456db85a477898b3e05e (png 9bcd0270b20147b8af5f91c28f38ffff) | VISUALLY CHECKED |
| BIZ-R01 | Business: Заявки (список, Подтвердить/Отклонить/Назначить) | Launch light | 7f22bedbb06d46f2ac3eb087816bf8e7 (png 8fd04e8985b94c39b59350d5f72c64e3) | generated, VISUALLY CHECKED (chip «Организация» — выбор организации не подтверждён API) |
| BIZ-R02 | Business: Заявка (назначить, перенести, отменить) | Launch light | 37ccabe64ae54f3a9c405a274effc337 (png 480fda730a6440359909a135848f3f92) | superseded by v2 ("звоните по телефону") |
| BIZ-R02 v2 | Business: Заявка | Launch light | 61dffd08cc83434ca270a4e1955495d5 (png b703d6f3d7254508a72d2bb199de3ede) | VISUALLY CHECKED |
| BIZ-R03 | Business: Назначить специалиста (sheet) | Launch light | d4ca17daaddd4a399959c5f316bf917b (png 02f8fffc2d8e430c98c61a1dc5c71cb7) | superseded by v2 (unlinked specialist looked selectable) |
| BIZ-R03 v2 | Business: Назначить специалиста (Данияр disabled) | Launch light | 238967776ffe4d33a1d7c48912bb2609 (png ec7780ca64844c43b177235f333e031c) | VISUALLY CHECKED (фон: дубль «Специалист: Специалист:» и статус «Ожидает назначения» вместо «Подтверждено» — мелкое замечание) |
| BIZ-R04 | Business: Специалисты (read-only) | Launch light | 552cf952dba6400fa0be3da754c88184 (png c0eb07a35f0b44e9b1d971e32c09c9c0) | VISUALLY CHECKED |
| BIZ-R05 | Business: Услуги (список, Отключить, Добавить) | Launch light | b870d033214c40acb5b53ed7142a9468 (png 1cc51972614d402fa569d4c39f6b50e3) | VISUALLY CHECKED (экран создания услуги не спроектирован) |
| SH-013D | Нет подключения (dark) | Launch dark | 60cc44fd548e49749a6eeb46c259eefc (png 7a3c33f3a0014e63bf62f41269baf50e) | generated, VISUALLY CHECKED |
| SH-011D | Заставка (dark) | Launch dark | 20ef5f33addf417c8b553bf417d6e1ce (png cb6035b32bb9467da549b96041506372) | generated via edit, PNG NOT viewed (came back inline); needs visual check |
| SH-011D v2 | Заставка (dark), трек прогресса #262936 (v1 `20ef5f33…` superseded: трек #a8aabc сливался с полосой #b8c4ff) | Launch dark | 6264636d98d5448790ee04e4da54c341 (png af49c4a780544b639d65c76345e56db4) | HTML verified (track bg-[#262936]); PNG NOT viewed |
| SH-012D | Онбординг 1 (dark) | Launch dark | f66e83f95e354c8aa04418cd71a4cbb4 (png e95109067d5540afbe767ae211f0dce1) | generated via edit, VISUALLY CHECKED |
| SH-014D | Онбординг 2 (dark) | Launch dark | 343acd482f7743509ee3e4a309c1bec8 (png 4db4d4cd6d4f485ca8ef27a96ed4f768) | generated via edit, VISUALLY CHECKED |
| SH-015D | Онбординг 3 (dark) | Launch dark | 477cdaaf0c8542d49405997fb79b4c24 (png b044e74e6c094acb85d0c4d985b9ad76) | generated via edit, VISUALLY CHECKED |
| SH-013 | Нет подключения к интернету | Launch light | 0ff355c960854046b816089fe7dec993 (png fb2b689011e14ee680a2c1a9768f5667) | generated, VISUALLY CHECKED (title wraps to two lines, acceptable) |

## Not done (explicit)
Still NOT created: map address picker, edit profile, order details, language and theme sheets as full screens (language sheet exists only in DS-001), account security, loading/error/offline screens per page, resend-active state, dark variants of all new screens, KK and EN variants, full Home Services journey (catalog → service → form → slot → confirm → tracking → review) and complete Business/Pro/Control scenarios. Flutter implementation, DEV APK and merge to main are NOT started.
