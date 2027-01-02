# Провайдеры (проверено по открытым источникам 2026-12-30)

| Провайдер | Где в РК | Сервисы | Terraform | Оговорки |
|---|---|---|---|---|
| Yandex Cloud KZ | Караганда, одна зона `kz1-a` | VM, VPC, ALB, S3, PostgreSQL, K8s, Lockbox, KMS, registry | `yandex-cloud/yandex` 0.272.0 | дороже по VM |
| Servercore | Алматы | VM, LB, S3, K8s, DBaaS | поддержка заявлена, своего провайдера в реестре нет | НДС в ценах не подтверждён |
| PS Cloud | Алматы, Астана | VM, VPC, LB, S3, K8s, PostgreSQL | `openstack` | прайс от 2025-10, нужен запрос |
| QazCloud, Казахтелеком | РК | IaaS | не найден | цен и API не найдено |
| AWS, Azure, Google, Oracle | региона в РК не найдено | — | — | — |

Задержка из Алматы (wondernetwork.com): Караганда ~14 мс, Франкфурт ~98–125 мс.

VM 2 vCPU / 4 ГБ в месяц без диска и IP: Yandex 19 507 ₸, PS Cloud 16 680 ₸ (старый прайс), Servercore 13 283 ₸.
Non-HA PostgreSQL 2/8/100 ГБ: Yandex ~51 800 ₸, Servercore ~50 800 ₸.

Закон: 94-V, ст. 12 (локализация) и ст. 16 (трансграничная передача). Текст сверен по неофициальному зеркалу, не по
adilet.zan.kz; статус копий и логов за рубежом не определён. **Нужно заключение юриста.**

Источники: https://yandex.cloud/ru-kz/docs/overview/concepts/geo-scope, https://api.yandexcloud.kz/endpoints,
https://servercore.com/price-update/, https://www.ps.kz/ru/news/new-tariff-2025,
https://wondernetwork.com/pings/Almaty, https://pavlodar.com/zakon/?dok=05410&uro=080015
