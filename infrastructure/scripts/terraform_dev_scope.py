#!/usr/bin/env python3
"""Scope rules of the `dev` Terraform plan (used by terraform-plan.yml).

  backends  stdin: `terraform state list`; env HS_FREE, HS_TAG, BEAUTY_FREE, BEAUTY_TAG, FLAGS_FREE,
            FLAGS_TAG, CORE_FREE, CORE_TAG. Prints TF_VAR_deployed_backends: every backend
            that already has a Render service in the state (so an input that is off never proposes destroying it) plus every enabled one.
  guard     argv: plan JSON. The plan may only CREATE the Beauty and platform_db Neon resources and the Render service of an enabled input.
"""
import json
import os
import re
import sys

IMAGES = {
    "home-services": ("ghcr.io/adatkashov/zangar-home-services", "HS"),
    "beauty": ("ghcr.io/adatkashov/zangar-beauty", "BEAUTY"),
    "feature-flags": ("ghcr.io/adatkashov/zangar-feature-flags", "FLAGS"),
    "platform-core": ("ghcr.io/adatkashov/zangar-platform-core", "CORE"),
}
# A service created by this plan must start from a published build; these have no "bootstrap" tag to fall back on.
NEEDS_COMMIT_TAG = {"beauty": "beauty_image_tag", "feature-flags": "feature_flags_image_tag",
                    "platform-core": "platform_core_image_tag"}
STATE_SERVICE = re.compile(r'module\.render\["([^"]+)"\]\.render_web_service\.')
# Database keys, not service names: feature-flags and platform-core use platform_db (ADR-024/025).
NEON_ISOLATED = tuple(f'module.{module}["{key}"].' for key in ("beauty", "platform") for module in ("database", "neon_isolated"))
TAG = re.compile(r"[A-Za-z0-9_.-]{1,128}")


def enabled(env):
    return [name for name, (_, prefix) in IMAGES.items() if env.get(prefix + "_FREE") == "true"]


def deployed_backends(state_lines, env):
    existing = {m.group(1) for line in state_lines if (m := STATE_SERVICE.match(line.strip()))}
    unknown = existing - IMAGES.keys()
    if unknown:
        raise ValueError("Render services in state without a known image: " + ", ".join(sorted(unknown)))
    result = {}
    for name, (image, prefix) in IMAGES.items():
        requested = name in enabled(env)
        if not requested and name not in existing:
            continue
        # The tag of an existing service is ignored by Terraform (runtime_source); it matters only when creating.
        tag = env.get(prefix + "_TAG") or "bootstrap" if requested else "bootstrap"
        if not TAG.fullmatch(tag):
            raise ValueError("invalid image tag for " + name)
        if name in NEEDS_COMMIT_TAG and name not in existing and not re.fullmatch(r"sha-[0-9a-f]{40}", tag):
            raise ValueError(NEEDS_COMMIT_TAG[name] + " must be sha-<40 hex> of a published image build")
        result[name] = {"image_url": image, "image_tag": tag}
    return result


def violations(plan, env):
    allowed = NEON_ISOLATED + tuple(f'module.render["{name}"].' for name in enabled(env))
    bad = []
    for change in plan.get("resource_changes") or []:
        actions = change["change"]["actions"]
        if actions in (["no-op"], ["read"]):
            continue
        if actions != ["create"] or not change["address"].startswith(allowed):
            bad.append(f'{change["address"]} {"+".join(actions)}')
    return bad


def main(argv):
    try:
        if argv[1:] == ["backends"]:
            print(json.dumps(deployed_backends(sys.stdin, os.environ), separators=(",", ":")))
            return 0
        if len(argv) == 3 and argv[1] == "guard":
            with open(argv[2], encoding="utf-8") as f:
                bad = violations(json.load(f), os.environ)
            print("out-of-scope or non-create changes: " + (", ".join(bad) or "none"))
            return 1 if bad else 0
    except ValueError as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
