#!/usr/bin/env python3
"""Monthly cost estimate for Yandex Cloud Kazakhstan. Sizes of DEV/STAGE/PROD come from the Terraform roots.

  python3 infrastructure/finops/cost_model.py          print the Markdown tables
  python3 infrastructure/finops/cost_model.py --write  refresh the tables in docs/infrastructure/COST_MODEL.md
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOC = ROOT / "docs/infrastructure/COST_MODEL.md"
HOURS = 730
# KZT, VAT 16% included, list prices from 2026-01-01, read 2026-12-30 (sources in COST_MODEL.md).
VCPU, RAM = 8.7000, 2.3304  # per hour: vCPU (100% Ice Lake), GB of RAM
DB_VCPU, DB_RAM, DB_DISK = 13.5161, 3.6250, 0.1497  # per hour: vCPU, GB RAM, GB of network-ssd
ALB_UNIT, PUBLIC_IP, NAT = 18.3839, 2.0196, 3.0036  # per hour
SNAPSHOT, REGISTRY = 0.0360, 0.0345  # per GB-hour
SSD_MONTH, OBJECT_MONTH = 100.0, 16.7  # per GB-month
EGRESS, FREE_EGRESS_GB = 12.6875, 100  # per GB after the free allowance


def terraform_size(environment):
    text = (ROOT / f"infrastructure/terraform/environments/kz-{environment}/main.tf").read_text()
    block = re.search(r"size\s*=\s*\{(.*?)\}", text, re.S).group(1)
    return {key: int(value) if value.isdigit() else value.strip('"')
            for key, value in re.findall(r'(\w+)\s*=\s*("[^"]*"|\d+)', block)}


def db_preset(preset):
    """s3-c2-m8 -> (2 vCPU, 8 GB)."""
    match = re.fullmatch(r"s3-c(\d+)-m(\d+)", preset)
    return int(match.group(1)), int(match.group(2))


def vm(cores, memory, disk):
    return (cores * VCPU + memory * RAM) * HOURS + disk * SSD_MONTH


def environment_cost(app, identity, database, *, alb_units=2, object_gb=20, registry_gb=0, egress_gb=0,
                     monitoring=False):
    """app/identity: (hosts, vCPU, GB); database: (hosts, vCPU, GB, disk GB)."""
    hosts, vcpu, ram, disk = database
    return {
        "Серверы приложений": app[0] * vm(app[1], app[2], 30),
        "Серверы Keycloak": identity[0] * vm(identity[1], identity[2], 30),
        "PostgreSQL (managed)": hosts * (vcpu * DB_VCPU + ram * DB_RAM + disk * DB_DISK) * HOURS,
        # 2 vCPU / 2 GB at a 20% share; priced as a full share, so this is an upper bound.
        "Bastion (не более)": vm(2, 2, 20) + PUBLIC_IP * HOURS,
        "Узел мониторинга": vm(2, 4, 20 + 50) if monitoring else 0,
        "Балансировщик, IP, NAT": (alb_units * ALB_UNIT + PUBLIC_IP + NAT) * HOURS,
        "Объектное хранилище и реестр": object_gb * OBJECT_MONTH + registry_gb * REGISTRY * HOURS,
        "Исходящий трафик": max(0, egress_gb - FREE_EGRESS_GB) * EGRESS,
    }


def from_size(size, app_hosts=None, **kwargs):
    vcpu, ram = db_preset(size["db_preset"])
    return environment_cost((app_hosts or size["app_min"], size["app_cores"], size["app_memory_gb"]),
                            (size["id_count"], size["id_cores"], size["id_memory_gb"]),
                            (size["db_hosts"], vcpu, ram, size["db_disk_gb"]), **kwargs)


def production():
    size = terraform_size("prod")
    return {
        "Минимальная": environment_cost((1, 4, 8), (1, 2, 4), (1, 2, 8, 50), egress_gb=100, monitoring=True),
        "Рекомендуемая (kz-prod)": from_size(size, object_gb=100, registry_gb=20, egress_gb=500, monitoring=True),
        "Масштабируемая": environment_cost((6, 8, 16), (3, 4, 8), (3, 8, 32, 500), alb_units=6, object_gb=2000,
                                           registry_gb=100, egress_gb=5000, monitoring=True),
    }


def platform():
    server = vm(8, 16, 50) + 200 * SSD_MONTH + PUBLIC_IP * HOURS
    runner = vm(8, 16, 100)
    return {
        "Сервер GitLab (8 vCPU / 16 ГБ, 250 ГБ SSD, IP)": server,
        "Один runner (8 vCPU / 16 ГБ, 100 ГБ SSD)": runner,
        "NAT, снапшоты ~200 ГБ, копии 200 ГБ": NAT * HOURS + 200 * SNAPSHOT * HOURS + 200 * OBJECT_MONTH,
    }


def monitoring_options():
    """One environment; data disk next to the 20 GB boot disk. Sizes are assumptions, nothing is measured."""
    rows = {f"Отдельный узел 2/4, диск данных {d} ГБ": vm(2, 4, 20 + d) for d in (50, 100, 200)}
    rows.update({"Отдельный узел 2/8, диск данных 100 ГБ": vm(2, 8, 120),
                 "Отдельный узел 4/8, диск данных 100 ГБ": vm(4, 8, 120),
                 "Отдельный узел 4/8, диск данных 200 ГБ": vm(4, 8, 220),
                 "Вместе с узлом приложений или Keycloak (+4 ГБ, +50 ГБ)": 4 * RAM * HOURS + 50 * SSD_MONTH,
                 "Вместе с bastion (+2 ГБ, +50 ГБ)": 2 * RAM * HOURS + 50 * SSD_MONTH})
    return rows


def money(value):
    return f"{round(value / 100) * 100:,}".replace(",", " ")


def table(columns):
    names = list(columns)
    rows = list(columns[names[0]])
    lines = ["| Статья, ₸/мес | " + " | ".join(names) + " |", "|---|" + "---:|" * len(names)]
    lines += ["| " + row + " | " + " | ".join(money(columns[n][row]) for n in names) + " |" for row in rows]
    lines.append("| **Итого** | " + " | ".join(f"**{money(sum(columns[n].values()))}**" for n in names) + " |")
    return "\n".join(lines)


def render():
    prod = production()
    non_prod = {"DEV": from_size(terraform_size("dev")), "STAGE": from_size(terraform_size("stage"))}
    gitlab = platform()
    total = {name: sum(cost.values()) for name, cost in prod.items()}
    staging = sum(non_prod["STAGE"].values())
    everything = total["Рекомендуемая (kz-prod)"] + staging + sum(gitlab.values())
    return "\n\n".join([
        "### PROD: три конфигурации", table(prod),
        "### DEV и STAGE в облаке (необязательны: сегодня DEV бесплатен на Render/Neon)", table(non_prod),
        "### Мониторинг: варианты на одно окружение",
        "\n".join(["| Вариант | ₸/мес |", "|---|---:|"] + [f"| {k} | {money(v)} |" for k, v in monitoring_options().items()]),
        "### Self-managed GitLab",
        "\n".join(["| Статья | ₸/мес |", "|---|---:|"] + [f"| {k} | {money(v)} |" for k, v in gitlab.items()]
                  + [f"| **Итого** | **{money(sum(gitlab.values()))}** |"]),
        f"**Рекомендуемый старт (PROD + STAGE + GitLab): около {money(everything)} ₸ в месяц, "
        f"{money(everything * 12)} ₸ в год.**",
    ])


def main(argv):
    if argv[1:] == ["--write"]:
        text = DOC.read_text()
        start, end = "<!-- cost:start -->", "<!-- cost:end -->"
        head, rest = text.split(start)
        DOC.write_text(head + start + "\n" + render() + "\n" + end + rest.split(end)[1])
    else:
        print(render())


if __name__ == "__main__":
    main(sys.argv)
