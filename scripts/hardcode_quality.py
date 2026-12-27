"""Gate against unjustified hardcode and committed credentials (docs/engineering/HARDCODE.md).

Checks the working tree; there is no baseline: any finding fails. Secrets in history are gitleaks' job
(secret-scan.yml); the credential rules here only catch the obvious literal before it is committed.
A justified exception is either a path in the rule's `allow` list below, or `hardcode-ok: <reason>` on the line.
"""
import dataclasses
import pathlib
import re
import subprocess
import sys


@dataclasses.dataclass(frozen=True)
class Rule:
    name: str
    pattern: str
    include: str
    message: str
    allow: tuple = ()
    comments: bool = False  # also check comment lines


DART = r'(apps/[^/]+|packages/[^/]+)/lib/.*\.dart'
JAVA = r'services/[^/]+/src/main/java/.*\.java'
CONFIG = r'services/[^/]+/src/main/resources/.*\.(yml|yaml|properties)'
MARKER = re.compile(r'hardcode-ok:\s*\S')

RULES = (
    Rule('private-key', r'-----BEGIN [A-Z ]*PRIVATE KEY-----\s*[A-Za-z0-9+/]{20}',
         r'(apps|packages|services|platform|infrastructure|scripts|\.github)/.*', 'private key material', comments=True),
    Rule('credentials-in-url', r'\b(postgres(ql)?|redis|amqps?|https?|jdbc:\w+)://[^/\s:\'"$@{}<>]+:[^@\s\'"$/{}<>]+@',
         r'(apps|packages|services|platform|infrastructure|scripts|\.github)/(?!.*test).*',
         'password inside a URL', comments=True),
    Rule('secret-literal', r'(?i)\b\w*(password|client_?secret|api_?key|private_?key|login_code)\w*\s*[:=]\s*[\'"][^\'"$\s{}<]{8,}[\'"]',
         rf'{DART}|{JAVA}|{CONFIG}', 'secret value in source; read it from the environment'),
    Rule('dart-url', r'[\'"](https?|wss?)://[\w$]', DART, 'URL literal; take it from AppConfig / --dart-define',
         allow=(r'(apps|packages)/[^/]+/lib/(.*/)?config\.dart',)),
    Rule('dart-address', r'\b(localhost|10\.0\.2\.2|127\.0\.0\.1|[\w-]+\.onrender\.com|[\w-]+\.neon\.tech)\b', DART,
         'environment host in application code',
         allow=(r'(apps|packages)/[^/]+/lib/(.*/)?config\.dart', r'apps/zangar_control/lib/auth/web_session\.dart')),
    Rule('phone-number', r'\+7\d{10}\b', rf'{DART}|{JAVA}', 'phone number; test accounts belong to fixtures'),
    Rule('dart-city', r'[\'"](almaty|astana|shymkent)[\'"]', r'apps/[^/]+/lib/.*\.dart',
         'city slug; use the profile city or the one default constant',
         allow=(r'apps/zangar_business/lib/services/services_api\.dart', r'apps/zangar_client/lib/service_area\.dart',
                r'apps/zangar_client/lib/shell/city_picker_screen\.dart')),
    Rule('java-time-zone', r'ZoneId\.of\("Asia/', JAVA, 'use the shared time zone constant',
         allow=(r'services/home-services/.*/shared/WireTime\.java',)),
    Rule('java-default-city', r'"almaty"', r'services/home-services/src/main/java/.*', 'use shared/Defaults',
         allow=(r'services/home-services/.*/shared/Defaults\.java',)),
    Rule('java-operator-role', r'"super_admin"', JAVA, 'use OperatorRole.SUPER_ADMIN',
         allow=(r'services/home-services/.*/OperatorRole\.java',)),
    Rule('java-url-default', r'\$\{zangar\.[\w.-]+:https?://', JAVA, 'URL default belongs to application.yml'),
)


def _compile():
    return [(rule, re.compile(rule.pattern), re.compile(rf'(?:{rule.include})\Z'),
             [re.compile(a + r'\Z') for a in rule.allow]) for rule in RULES]


def analyse(files):
    """files: {repository-relative path: source}."""
    compiled = _compile()
    findings = []
    for path, source in sorted(files.items()):
        active = [c for c in compiled if c[2].match(path) and not any(a.match(path) for a in c[3])]
        if not active:
            continue
        for number, line in enumerate(source.splitlines(), 1):
            if MARKER.search(line):
                continue
            comment = line.lstrip().startswith(('//', '*', '/*', '#'))
            for rule, pattern, _, _ in active:
                if (rule.comments or not comment) and pattern.search(line):
                    # Never echo the line: it may hold a secret.
                    findings.append(f'{path}:{number}: [{rule.name}] {rule.message}')
    return findings


def tracked_files(root):
    listed = subprocess.run(['git', '-C', str(root), 'ls-files', '-z'], check=True, capture_output=True).stdout
    for name in listed.decode().split('\0'):
        if not name or not any(c.match(name) for _, _, c, _ in _compile()):
            continue
        try:
            yield name, (root / name).read_text(encoding='utf-8')
        except (UnicodeDecodeError, FileNotFoundError):
            continue


def main():
    findings = analyse(dict(tracked_files(pathlib.Path(__file__).resolve().parent.parent)))
    for finding in findings:
        print(finding)
    print(f'hardcode: {len(findings)} findings')
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
