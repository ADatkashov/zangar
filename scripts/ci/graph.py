#!/usr/bin/env python3
"""Machine-derived CI dependency graph.

The required-CI gate trusts each workflow's `on.pull_request.paths`. This module derives, from the
repository itself, what every path-filtered workflow really reads (commands, composite actions, called
scripts, Dockerfile COPY, pubspec path dependencies, relative references, contract consumers, the
service registry) so tests can fail when a filter misses a dependency. The analysis is static and
heuristic: inputs that only exist at run time must be listed in DECLARED.

    python scripts/ci/graph.py check                 # print missing inputs
    python scripts/ci/graph.py impact PATH...        # affected workflows, safe fallback for unknown paths
    python scripts/ci/graph.py doc [--write FILE]    # docs/ci-cd/DEPENDENCY_GRAPH.md
"""
import argparse
import fnmatch
import functools
import json
import posixpath
import re
import subprocess
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from scripts.required_ci_workflows import event_filter, load_workflows, path_matches, required_workflows  # noqa: E402

APPS = ("client", "business", "pro", "control")
PLATFORM_DIRS = ("android", "ios", "web", "linux", "macos", "windows")
CONTRACT_ENV = {"ZANGAR_HOME_SERVICES_URL": "home-services", "ZANGAR_BEAUTY_URL": "beauty",
                "ZANGAR_FLAGS_URL": "feature-flags"}
# Inputs a static scan cannot see (paths assembled at run time). Key: the file that reads them.
DECLARED = {
    "infrastructure/database-dr/drill.py": (
        "services/*/src/main/resources/db/migration/*", "services/*/src/main/resources/ops/*",
        "services/*/ops/check-runtime-grants.sql"),
    "platform/identity/scripts/kc_realm.py": ("platform/identity/keycloak/realms/*",),
}
# (workflow, path glob) deliberately not covered by the filter. Every entry needs a reason.
EXEMPT = {
    ("business-design.yml", "*"): "renders review screenshots only; business-app.yml runs the same tests",
    ("identity-spike.yml", "templates/spring-service/*"):
        "historic spike; the template is verified by template.yml and identity-extended.yml",
    ("home-services.yml", "platform/identity/scripts/render_env.py"):
        "run only by the dispatch-only DEV fixture scripts; their offline tests replace the call",
    ("home-services.yml", "apps/zangar_business/assets/welcome_briefcase.png"):
        "read only by the dispatch-only DEV onboarding capture",
    ("database-dr.yml", "services/platform-core/*"):
        "the recovery drill has no platform-core domain yet (nothing of it is deployed)",
}
SCANNABLE = (".dart", ".kts", ".gradle", ".java", ".py", ".sh", ".yml", ".yaml", ".js", ".mjs")
RELATIVE = re.compile(r"""['"]((?:\.\./)+[^'"*{}]*)['"]""")
TOKEN = re.compile(r"[\w.$~{}/-]+")


class Repo:
    def __init__(self, root=ROOT):
        self.root = Path(root)
        out = subprocess.run(["git", "-C", str(root), "ls-files", "-z"], capture_output=True, check=True).stdout
        self.files = {p for p in out.decode("utf-8", "surrogateescape").split("\0") if p}
        self.dirs = {"/".join(p.split("/")[:i]) for p in self.files for i in range(1, p.count("/") + 1)}

    def read(self, path):
        try:
            return (self.root / path).read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            return ""

    @functools.lru_cache(maxsize=None)
    def under(self, directory):
        if not directory:
            return tuple(sorted(self.files))
        return tuple(sorted(f for f in self.files if f.startswith(directory + "/")))

    def pubspec_deps(self, package):
        """Direct path dependencies of a pubspec directory (dependencies, dev and overrides)."""
        spec = yaml.safe_load(self.read(f"{package}/pubspec.yaml")) or {}
        found = []
        for section in ("dependencies", "dev_dependencies", "dependency_overrides"):
            for value in (spec.get(section) or {}).values():
                if isinstance(value, dict) and "path" in value and "git" not in value:
                    target = posixpath.normpath(posixpath.join(package, value["path"]))
                    if f"{target}/pubspec.yaml" in self.files:
                        found.append(target)
        return found

    def transitive_deps(self, package):
        seen, todo = [], [package]
        while todo:
            for dep in self.pubspec_deps(todo.pop()):
                if dep != package and dep not in seen:
                    seen.append(dep)
                    todo.append(dep)
        return sorted(seen)

    def package_of(self, path):
        parts = path.split("/")
        for depth in range(len(parts), 0, -1):
            candidate = "/".join(parts[:depth])
            if f"{candidate}/pubspec.yaml" in self.files or f"{candidate}/settings.gradle" in self.files:
                return candidate
        return "/".join(parts[:-1])


def dockerfile_inputs(repo, context, dockerfile=None):
    """Files a `docker build` of this context reads: the Dockerfile, .dockerignore and COPY/ADD sources."""
    dockerfile = dockerfile or posixpath.join(context, "Dockerfile")
    found = {f for f in (dockerfile, posixpath.join(context, ".dockerignore")) if f in repo.files}
    text = re.sub(r"\\\n", " ", repo.read(dockerfile))
    skips_tests = "-x test" in text  # test sources are copied but never compiled
    for line in text.splitlines():
        words = line.split()
        if not words or words[0].upper() not in ("COPY", "ADD") or any(w.startswith("--from=") for w in words):
            continue
        for source in [w for w in words[1:] if not w.startswith("--")][:-1]:
            target = posixpath.normpath(posixpath.join(context, source))
            if target == context:
                found.update(repo.under(context))
            elif target in repo.files:
                found.add(target)
            else:
                # Optional stages (spi-prebuilt) copy git-ignored build output: nothing tracked, nothing added.
                found.update(repo.under(target))
                found.update(f for f in repo.files if "*" in source and fnmatch.fnmatch(f, target))
    if skips_tests:
        found = {f for f in found if not f.startswith(posixpath.join(context, "src/test/"))}
    return found


class Collector:
    def __init__(self, repo):
        self.repo = repo
        self.inputs = {}  # path -> why
        self.seen = set()

    def add(self, path, why, flavors=frozenset()):
        if path not in self.repo.files:
            return
        self.inputs.setdefault(path, why)
        if path in self.seen:
            return
        self.seen.add(path)
        for pattern in DECLARED.get(path, ()):
            for match in self.repo.files:
                if fnmatch.fnmatch(match, pattern):
                    self.add(match, f"declared input of {path}")
        if path.endswith(SCANNABLE) and not path.startswith(".github/workflows/"):
            self.scan(path, flavors)

    def add_dir(self, directory, why, flavors, dependency=False):
        repo = self.repo
        is_pub = f"{directory}/pubspec.yaml" in repo.files
        gradle = f"{directory}/settings.gradle" in repo.files
        for path in repo.under(directory):
            parts = path[len(directory) + 1:].split("/")
            # Dockerfiles are inputs only of a `docker build`, which is analysed separately.
            if path.endswith(".md") or parts[-1] in ("LICENSE", "Dockerfile", ".dockerignore", "gradlew.bat"):
                continue
            if len(parts) > 1 and parts[0] == "docs":
                continue
            # A dependency is compiled with the consumer's lock file and analysis options, not its own.
            if dependency and parts in (["pubspec.lock"], ["analysis_options.yaml"]):
                continue
            if is_pub and len(parts) > 1:
                if parts[0] in PLATFORM_DIRS and parts[0] not in flavors:
                    continue
                if parts[0] in ("test", "integration_test", "example") and (dependency or "test" not in flavors):
                    continue
            if gradle and parts[:2] == ["src", "test"] and "test" not in flavors:
                continue
            self.add(path, why, flavors)
        if is_pub:
            for dep in repo.transitive_deps(directory):
                key = ("pub", dep, frozenset(flavors))
                if key not in self.seen:
                    self.seen.add(key)
                    self.add_dir(dep, f"pubspec dependency of {directory}", flavors, dependency=True)

    def relative(self, path, text, flavors):
        """`../` references to files outside the referring component (tests, Gradle, Java, compose)."""
        component = self.repo.package_of(path)
        for ref in RELATIVE.findall(text):
            if "$" in ref:
                ref = ref.split("$")[0].rsplit("/", 1)[0]
            # Relative to the file, or to any directory between it and its component (tool working directories).
            bases = [posixpath.dirname(path)]
            while bases[-1] != component and bases[-1].startswith(component + "/"):
                bases.append(posixpath.dirname(bases[-1]))
            for base in [*bases, component]:
                target = posixpath.normpath(posixpath.join(base, ref))
                if target in self.repo.files:
                    self.add(target, f"referenced by {path}", flavors)
                elif (target in self.repo.dirs and component != target
                      and not component.startswith(target + "/") and not target.startswith(component + "/")):
                    for child in self.repo.under(target):
                        self.add(child, f"referenced by {path}", flavors)

    def scan(self, path, flavors):
        repo, text = self.repo, self.repo.read(path)
        here = posixpath.dirname(path)
        if not path.endswith((".js", ".mjs")):  # JS `../` literals here are output directories
            self.relative(path, text, flavors)
        if path.endswith((".yml", ".yaml")):
            for context, dockerfile in re.findall(r"context:\s*([^,}\s]+)[,\s]+dockerfile:\s*([^,}\s]+)", text):
                context = posixpath.normpath(posixpath.join(here, context))
                for found in dockerfile_inputs(repo, context, posixpath.join(context, dockerfile)):
                    self.add(found, f"docker build in {path}", flavors)
            for mount in re.findall(r"(?:-\s*|\[\"?)(\./[\w./-]+):", text):
                target = posixpath.normpath(posixpath.join(here, mount))
                for found in (target,) if target in repo.files else repo.under(target):
                    self.add(found, f"mounted by {path}", flavors)
            return
        if not path.endswith((".py", ".sh", ".js", ".mjs")):
            return
        text = re.sub(r"""\$\(dirname ["']?\$0["']?\)|\$\{?(?:here|HERE)\}?""", here or ".", text)
        bases = [here, ""]
        moved = re.search(r"""cd ["']?([\w./-]+?/\.\.(?:/\.\.)*)["']?(?:\s|$)""", text)
        if moved:
            bases.insert(0, posixpath.normpath(moved.group(1)))
        for token in TOKEN.findall(text):
            if "/" not in token and not token.endswith((".py", ".sh", ".sql", ".env", ".yml", ".yaml")):
                continue
            for base in bases:
                target = posixpath.normpath(posixpath.join(base, token))
                if target in repo.files and not target.endswith(".md"):
                    self.add(target, f"used by {path}", flavors)
                    break
        if path.endswith(".py"):
            dirs = [here] + [d for d in re.findall(r"""["']([\w./-]+/[\w./-]+)["']""", text) if d in repo.dirs]
            for names in re.findall(r"^\s*(?:from|import)\s+([\w., ]+)", text, re.M):
                for name in re.split(r"[,\s]+", names.split(" import")[0]):
                    for directory in dirs:
                        self.add(posixpath.join(directory, f"{name}.py"), f"imported by {path}", flavors)
        elif path.endswith((".js", ".mjs")):
            for ref in re.findall(r"""(?:from|require\()\s*["'](\./[\w./-]+)["']""", text):
                self.add(posixpath.normpath(posixpath.join(here, ref)), f"imported by {path}", flavors)


def flavors_of(run_text):
    flavors = set()
    for flavor, pattern in (("test", r"flutter (?:test|analyze)"), ("android", r"flutter build apk|gradlew[^\n]*:app:"),
                            ("ios", r"flutter build ios"), ("web", r"flutter build web|--platform chrome")):
        if re.search(pattern, run_text):
            flavors.add(flavor)
    return frozenset(flavors)


def expand_matrix(job, text):
    matrix = (job.get("strategy") or {}).get("matrix") or {}
    results = [text]
    for key in set(re.findall(r"\$\{\{\s*matrix\.(\w+)\s*\}\}", text)):
        values = matrix.get(key) if isinstance(matrix, dict) else None
        if not isinstance(values, list):
            values = APPS if key == "app" else []
        results = [re.sub(r"\$\{\{\s*matrix\.%s\s*\}\}" % key, str(v), r) for r in results for v in values]
    return results


def join_path(cwd, value):
    value = re.sub(r"\$\{?\{?\s*(?:GITHUB_WORKSPACE|github\.workspace)\s*\}?\}?/?", "\0", value)
    if value.startswith("\0"):
        cwd, value = "", value[1:] or "."
    target = posixpath.normpath(posixpath.join(cwd, value))
    return "" if target == "." else target


BUILD_TOOLS = ("flutter", "dart", "npm")


def run_in(collector, words, cwd, flavors, why):
    """Commands whose input is the whole directory they run in (build tools), or named modules (unittest)."""
    repo = collector.repo
    command = next((w for w in words if "=" not in w), "")
    gradle = next((w for w in words if posixpath.basename(w) == "gradlew"), None)
    if gradle:
        project = join_path(cwd, words[words.index("-p") + 1]) if "-p" in words else cwd
        text = " ".join(words)
        if "-x test" not in text and re.search(r"(?<![\w-])(test|build|check)(?![\w-])", text):
            flavors = flavors | {"test"}
        if project:
            collector.add_dir(project, why, flavors)
    elif command in BUILD_TOOLS and cwd:
        collector.add_dir(cwd, why, flavors)
    if "unittest" in words and "discover" not in words:
        for module in words[words.index("unittest") + 1:]:
            collector.add(join_path(cwd, module.replace(".", "/") + ".py"), why, flavors | {"test"})
    for word in words:
        if word.endswith((".py", ".sh", ".js", ".mjs", ".yml", ".yaml")):
            collector.add(join_path(cwd, word), why, flavors)


def scan_commands(collector, script, cwd, flavors, why):
    repo = collector.repo
    script = re.sub(r"\\\n", " ", script)
    script = "\n".join(line for line in script.splitlines() if not line.lstrip().startswith("#"))
    for segment in re.split(r"\n|&&|;|\|", script):
        words = [w.strip("\"'()") for w in segment.split()]
        if not words:
            continue
        if words[0] == "cd" and len(words) > 1:
            moved = join_path(cwd, words[1])
            if moved in repo.dirs or moved == "":
                cwd = moved
            continue
        if "docker" in words and "build" in words and words[words.index("build") - 1] == "docker":
            context = join_path(cwd, words[-1])
            named = [words[i + 1] for i, w in enumerate(words[:-1]) if w == "-f"]
            for found in dockerfile_inputs(repo, context, join_path(cwd, named[0]) if named else None):
                collector.add(found, why, flavors)
            continue
        run_in(collector, words, cwd, flavors, why)
        for index, word in enumerate(words):
            candidate = word.split("=", 1)[-1].split(":")[0]
            after_s = index and words[index - 1] == "-s"
            if "/" not in candidate and not after_s:
                continue
            for target in (join_path(cwd, candidate), join_path("", candidate)):
                if target in repo.files and not target.endswith(".md"):
                    collector.add(target, why, flavors)
                elif target in repo.dirs and posixpath.basename(candidate) not in ("", ".", ".."):
                    collector.add_dir(target, why, flavors | {"test"} if after_s else flavors)
                else:
                    continue
                if posixpath.basename(target) == "gradlew":
                    for wrapper in repo.under(posixpath.join(posixpath.dirname(target), "gradle/wrapper")):
                        collector.add(wrapper, why, flavors)
                break


def scan_steps(collector, job, steps, default_cwd, flavors, why):
    repo = collector.repo
    for step in steps:
        uses, with_ = step.get("uses", ""), step.get("with") or {}
        if uses.startswith("./"):
            action = posixpath.normpath(uses)
            for path in repo.under(action):
                collector.add(path, why)
            spec = yaml.safe_load(repo.read(f"{action}/action.yml")) or {}
            for app in expand_matrix(job, str(with_.get("app", ""))):
                inner = [json.loads(json.dumps(s).replace("${{ inputs.app }}", app))
                         for s in spec.get("runs", {}).get("steps", [])]
                scan_steps(collector, job, inner, "", flavors, f"composite action {action}")
        elif uses.startswith("docker/build-push-action"):
            context = join_path("", str(with_.get("context", ".")))
            dockerfile = with_.get("file")
            for found in dockerfile_inputs(repo, context, dockerfile and join_path("", dockerfile)):
                collector.add(found, why, flavors)
        if "script" in with_:
            scan_commands(collector, str(with_["script"]), "", flavors, why)
        if "run" in step:
            for cwd in expand_matrix(job, step.get("working-directory") or default_cwd):
                cwd = join_path("", cwd) if cwd else ""
                for run in expand_matrix(job, step["run"]):
                    scan_commands(collector, run, cwd, flavors, why)


def workflow_inputs(repo, name, workflow):
    """{tracked path: reason} read by the workflow `name`."""
    collector = Collector(repo)
    collector.add(f".github/workflows/{name}", "the workflow itself")
    top = ((workflow.get("defaults") or {}).get("run") or {}).get("working-directory", "")
    for job_name, job in workflow["jobs"].items():
        if re.search(r"event_name\s*(==\s*'workflow_dispatch'|!=\s*'pull_request')", str(job.get("if", ""))):
            continue  # never runs for a pull request
        steps = job.get("steps") or []
        flavors = flavors_of("\n".join(str(s.get("run", "")) for s in steps))
        cwd = ((job.get("defaults") or {}).get("run") or {}).get("working-directory", top)
        scan_steps(collector, job, steps, cwd, flavors, f"job {job_name}")
    add_contracts(collector)
    return collector.inputs


def add_contracts(collector):
    """API contracts: apps that are built consume the OpenAPI of each backend they are configured for;
    a service consumes the contract of every service it declares in the registry."""
    repo = collector.repo
    sources = list(collector.inputs)
    built_apps = {p.split("/")[1] for p in sources if re.match(r"apps/[^/]+/(android|ios|web)/", p)}
    if built_apps:
        for path in sources:
            if re.match(r"(apps|packages)/[^/]+/lib/.*\.dart$", path):
                for variable in re.findall(r"fromEnvironment\(\s*'(ZANGAR_\w+_URL)'", repo.read(path)):
                    if variable in CONTRACT_ENV:
                        collector.add(f"services/{CONTRACT_ENV[variable]}/api/openapi.yaml",
                                      f"contract consumed by {path}")
    registry = yaml.safe_load(repo.read("architecture/service-registry.yaml"))["services"]
    name = collector.inputs and next(iter(collector.inputs))
    for service, spec in registry.items():
        # only the service's own test pipeline (the workflow named after it)
        if name == f".github/workflows/{service}.yml":
            for dependency in spec.get("dependencies", []):
                for path in repo.under(f"services/{dependency}/api"):
                    collector.add(path, f"registry: {service} depends on {dependency}")


def pull_request_filter(workflow):
    return event_filter(workflow, "pull_request")


def filtered_workflows(workflows):
    return {name: wf for name, wf in workflows.items()
            if (pull_request_filter(wf) or {}).get("paths")}


def exempt(name, path):
    return any(name == workflow and fnmatch.fnmatch(path, pattern) for workflow, pattern in EXEMPT)


def missing_inputs(repo, workflows):
    """{workflow: {path: reason}}: real inputs that the PR path filter does not match."""
    result = {}
    for name, workflow in sorted(filtered_workflows(workflows).items()):
        patterns = pull_request_filter(workflow)["paths"]
        gaps = {p: why for p, why in workflow_inputs(repo, name, workflow).items()
                if not path_matches(p, patterns) and not exempt(name, p)}
        if gaps:
            result[name] = gaps
    return result


def impact(repo, workflows, changed):
    """Workflows affected by `changed`. A path nothing knows about selects every PR workflow."""
    pr = [n for n, wf in workflows.items() if pull_request_filter(wf) is not None]
    known = set()
    for name, workflow in filtered_workflows(workflows).items():
        known.update(workflow_inputs(repo, name, workflow))
    patterns = [pattern for wf in filtered_workflows(workflows).values()
                for pattern in pull_request_filter(wf)["paths"] if not pattern.startswith("!")]
    unknown = [p for p in changed if not (p.endswith(".md") or p.startswith(("docs/", "design/"))
                                          or p in known or path_matches(p, patterns))]
    if unknown or not changed:
        return {"full": True, "unknown": unknown, "workflows": sorted(pr)}
    return {"full": False, "unknown": [], "workflows": sorted(set(required_workflows(workflows, changed))
                                                             | {"architecture.yml"})}


def component(path):
    parts = path.split("/")
    if parts[0] in ("apps", "packages", "services", "platform", "templates", "infrastructure", "spikes"):
        return "/".join(parts[:2])
    if parts[0] in ("scripts", ".github", "docs"):
        return "/".join(parts[:2]) if len(parts) > 2 else path
    return parts[0]


def render(repo, workflows):
    lines = ["# CI dependency graph", "",
             "Generated by `python scripts/ci/graph.py doc --write docs/ci-cd/DEPENDENCY_GRAPH.md`. Do not edit by hand.",
             "", "## Flutter path dependencies (transitive)", "", "| Component | Depends on |", "|---|---|"]
    for package in sorted(p.rsplit("/", 1)[0] for p in repo.files if re.match(r"(apps|packages)/[^/]+/pubspec\.yaml$", p)):
        deps = ", ".join(d.split("/")[1] for d in repo.transitive_deps(package)) or "-"
        lines.append(f"| {package} | {deps} |")
    registry = yaml.safe_load(repo.read("architecture/service-registry.yaml"))["services"]
    lines += ["", "## Declared service dependencies (service-registry.yaml)", "", "| Service | Depends on |", "|---|---|"]
    lines += [f"| {s} | {', '.join(spec['dependencies'])} |" for s, spec in sorted(registry.items()) if spec.get("dependencies")]
    lines += ["", "## Workflow inputs", "",
              "Components each path-filtered workflow really reads. `extra` counts tracked files the filter matches",
              "but the analysis does not see as an input (possible over-breadth; not proof by itself).", "",
              "| Workflow | Inputs | Missing | Extra |", "|---|---|---|---|"]
    gaps = missing_inputs(repo, workflows)
    for name, workflow in sorted(filtered_workflows(workflows).items()):
        inputs = workflow_inputs(repo, name, workflow)
        patterns = pull_request_filter(workflow)["paths"]
        extra = sum(1 for f in repo.files if f not in inputs and path_matches(f, patterns))
        parts = ", ".join(sorted({component(p) for p in inputs if not p.startswith(".github/workflows/")}))
        lines.append(f"| {name} | {parts or '-'} | {len(gaps.get(name, {}))} | {extra} |")
    lines += ["", "## Uncovered inputs", ""]
    for name, paths in gaps.items():
        lines.append(f"- {name}: " + ", ".join(f"`{p}`" for p in sorted(paths)))
    if not gaps:
        lines.append("None.")
    lines += ["", "## Exemptions", ""]
    lines += [f"- {w} `{p}`: {why}" for (w, p), why in sorted(EXEMPT.items())]
    return "\n".join(lines) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("command", choices=("check", "impact", "doc"))
    parser.add_argument("paths", nargs="*")
    parser.add_argument("--write")
    args = parser.parse_args(argv)
    repo, workflows = Repo(), load_workflows(ROOT / ".github/workflows")
    if args.command == "impact":
        print(json.dumps(impact(repo, workflows, args.paths), indent=2))
    elif args.command == "doc":
        text = render(repo, workflows)
        Path(args.write).write_text(text) if args.write else print(text, end="")
    else:
        gaps = missing_inputs(repo, workflows)
        for name, paths in gaps.items():
            print(name)
            for path, why in sorted(paths.items()):
                print(f"  {path}  ({why})")
        return 1 if gaps else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
