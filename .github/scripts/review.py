#!/usr/bin/env python3
"""PR/code review: Semgrep security rules, syntax checks, CFLint and review notes.
PR runs check what the PR changes. Other runs scan the whole repository with Semgrep."""
import hashlib, json, os, re, subprocess, sys, tempfile, urllib.request
import xml.dom.minidom  # nosemgrep: python.lang.security.use-defused-xml.use-defused-xml

TMP = os.environ.get("RUNNER_TEMP") or tempfile.gettempdir()
BASE = os.environ.get("BASE_SHA", "")
REGISTRY = os.environ.get("REGISTRY_RULES", "p/default p/security-audit p/owasp-top-ten").split()
CFLINT_URL = "https://github.com/cflint/CFLint/releases/download/CFLint-1.5.0/CFLint-1.5.0-all.jar"
CFLINT_SHA = "e2b76715c54a4bd44d4b8c3dd9b9d331689ff6ae6bb3bc3f86a29f7d440e325a"
BLOCKING = ("ERROR", "HIGH", "CRITICAL", "FATAL")

CF = ["*.cfm", "*.cfc"]
WEB = CF + ["*.js", "*.ts", "*.jsx", "*.tsx", "*.html", "*.htm"]
E, W = "ERROR", "WARNING"
INPUT = r"(?:url|form|cookie|cgi)\."
P = "Fix: pass values as parameters: tag <cfqueryparam value=\"#url.id#\" cfsqltype=\"cf_sql_integer\">, script queryExecute(\"... id = :id\", {id: {value: url.id, cfsqltype: \"cf_sql_integer\"}})."

# (id, severity, files, message with fix, regex)
RULES = [
 # ----- CFML tag mode -----
 ("tag-sql-injection", E, CF, "User input in cfquery (SQL injection). " + P,
  rf"(?is)<cfquery\b[^>]*>(?:(?!</cfquery>|#{INPUT}).)*(?:<cfqueryparam\b[^>]*>(?:(?!</cfquery>|<cfqueryparam|#{INPUT}).)*)*(?<!value=[\"'])#{INPUT}\w+#"),
 ("tag-sql-variable", W, CF, "Variable in cfquery without cfqueryparam. " + P,
  r"(?is)<cfquery\b[^>]*>(?:(?!</cfquery>|#[a-z_]).)*(?:<cfqueryparam\b[^>]*>(?:(?!</cfquery>|#[a-z_]|<cfqueryparam).)*)*(?<!value=[\"'])#[a-z_][\w.]*#"),
 ("tag-command-exec", E, CF, "cfexecute found. Fix: never pass user input; choose the program and arguments from a fixed list.",
  r"(?i)<cfexecute\b[^>]*>"),
 ("tag-user-include", E, CF, "User input picks the included file. Fix: map allowed keys to fixed templates with cfswitch.",
  rf"(?i)<cfinclude\b[^>]*#\s*{INPUT}[^>]*>"),
 ("tag-user-redirect", E, CF, "Open redirect. Fix: redirect only to an allowlisted or relative page.",
  r"(?i)<cflocation\b[^>]*url\s*=\s*[\"']#\s*(?:url|form)\.[^>]*>"),
 ("tag-user-file-path", E, CF, "User input in a cffile path (path traversal). Fix: use getFileFromPath() and a fixed base folder.",
  rf"(?i)<cffile\b[^>]*(?:file|source|destination)\s*=\s*[\"'][^\"']*#\s*{INPUT}[^>]*>"),
 ("tag-ssrf", E, CF, "User input chooses the cfhttp URL (SSRF). Fix: allowlist the hosts.",
  r"(?i)<cfhttp\b[^>]*\burl\s*=\s*[\"']#\s*(?:url|form)\.[^>]*>"),
 ("tag-file-upload", W, CF, "File upload. Fix: set accept, check the extension and size, store outside the web root.",
  r"(?i)<cffile\b[^>]*action\s*=\s*[\"']upload"),
 ("tag-csrf", W, CF, "POST form without a CSRF token. Fix: add <input type=\"hidden\" name=\"token\" value=\"#CSRFGenerateToken()#\"> and call CSRFVerifyToken(form.token).",
  r"(?is)<(?:cf)?form\b[^>]*method\s*=\s*[\"']post[\"'][^>]*>(?:(?!</(?:cf)?form>|csrf).)*</(?:cf)?form>"),
 ("tag-xss", W, CF, "Possible XSS. Fix: #encodeForHTML(url.name)# (use encodeForHTMLAttribute or encodeForJavaScript by context).",
  r"(?i)(?<!value=[\"'])#\s*(?:url|form|cookie)\.\w+\s*#"),
 # ----- CFML script mode -----
 ("script-sql-injection", E, CF, "queryExecute SQL built with variables. " + P,
  r"(?i)\bqueryExecute\s*\(\s*(?:\"[^\"]*#[a-z_][\w.]*#|'[^']*#[a-z_][\w.]*#|(?:\"[^\"]*\"|'[^']*')\s*&)"),
 ("script-sql-string", E, CF, "SQL string built from user input. " + P,
  rf"(?i)[\"'][^\"'\n]*\b(?:select\b[^\n]*\bfrom|insert\s+into|delete\s+from|update\s+\w+\s+set|where)\b[^\n]*?(?:&\s*{INPUT}|(?<!value=[\"'])#\s*{INPUT})"),
 ("script-command-exec", E, CF, "cfexecute in script. Fix: never pass user input; use a fixed list of commands.",
  r"(?i)\bcfexecute\s*\(|\bcfexecute\s+name\s*=|(?m:^\s*execute\s+name\s*=)"),
 ("script-user-include", E, CF, "User input picks the included file. Fix: use a switch with fixed templates.",
  r"(?i)\binclude\s+[\"']?#?\s*(?:url|form|cookie|cgi)\.\w+"),
 ("script-user-redirect", E, CF, "Open redirect. Fix: redirect only to an allowlisted page.",
  r"(?i)\b(?:cf)?location\s*\(\s*(?:url\s*=\s*)?[\"']?#?\s*(?:url|form)\.\w+"),
 ("script-user-file-path", E, CF, "User input in a file path (path traversal). Fix: use getFileFromPath() and a fixed base folder.",
  r"(?i)\bfile(?:read|readbinary|write|delete|open|move|copy)\s*\([^;\n]*\b(?:url|form|cookie)\."),
 ("script-ssrf", E, CF, "User input chooses the HTTP URL (SSRF). Fix: allowlist the hosts.",
  r"(?i)\b(?:cfhttp|http)\s*\([^;\n]*\burl\s*=\s*[\"']?#?\s*(?:url|form)\."),
 ("script-xss", W, CF, "Possible XSS. Fix: writeOutput(encodeForHTML(url.name));",
  r"(?i)\bwriteOutput\s*\((?:(?!encodeFor)[^;\n])*\b(?:url|form|cookie)\.\w+"),
 ("script-file-upload", W, CF, "File upload. Fix: restrict types, check size, store outside the web root.",
  r"(?i)\bfileUpload(?:All)?\s*\("),
 # ----- both modes -----
 ("evaluate-user-input", E, CF, "evaluate() on user input. Fix: use bracket notation, e.g. form[\"field_\" & i].",
  r"(?i)\bevaluate\s*\([^)\n]*\b(?:url|form|cgi|cookie)\."),
 ("evaluate-usage", W, CF, "Avoid evaluate(). Fix: use bracket notation.", r"(?i)\bevaluate\s*\("),
 ("xml-parse", W, CF, "xmlParse(): disable external entities.", r"(?i)\bxmlParse\s*\("),
 ("deserialize", W, CF, "Never deserialize untrusted data.", r"(?i)\bobjectLoad\s*\("),
 ("debug-dump", W, CF, "Debug output. Remove before release.", r"(?i)<cfdump\b|\bwriteDump\s*\("),
 # ----- JavaScript, including inline scripts -----
 ("js-eval", E, WEB, "eval() runs arbitrary code. Fix: use JSON.parse() or a lookup object.", r"(?<![\w.])eval\s*\("),
 ("js-dom-xss", W, WEB, "Possible DOM XSS. Fix: use textContent, or sanitize the HTML first.",
  r"\.innerHTML\s*\+?=(?!\s*[\"'][^\"'+]*[\"']\s*;)|\bdocument\.write\s*\("),
]

errors, notes, problems = [], [], []

def add(severity, path, line, rule, message):
    block = severity in BLOCKING
    (errors if block else notes).append(f"`{path}` line {line}, **{rule}**: {message}")
    safe = f"{rule}: {message}".replace("%", "%25").replace("\r", "").replace("\n", "%0A")
    print(f"::{'error' if block else 'warning'} file={path},line={line}::{safe}")

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL)

def semgrep():
    rules = {"rules": [{"id": i, "severity": s, "languages": ["regex"], "message": m,
                        "pattern-regex": x, "paths": {"include": p}} for i, s, p, m, x in RULES]}
    rule_file, result = os.path.join(TMP, "rules.yml"), os.path.join(TMP, "semgrep.json")
    with open(rule_file, "w") as h:
        json.dump(rules, h)  # JSON is valid YAML
    cmd = ["semgrep", "scan", "--metrics=off", "--json", f"--output={result}"]
    if BASE and re.fullmatch(r"[0-9a-fA-F]{7,40}", BASE):
        cmd += ["--baseline-commit", BASE]
    for c in REGISTRY + [rule_file]:
        cmd += ["--config", c]
    if subprocess.run(cmd).returncode not in (0, 1) or not os.path.exists(result):  # nosemgrep: python.lang.security.audit.dangerous-subprocess-use-tainted-env-args.dangerous-subprocess-use-tainted-env-args
        problems.append("Semgrep did not run. Check the log.")
        return
    with open(result, encoding="utf-8") as h:
        for f in json.load(h)["results"]:
            add(f["extra"]["severity"], f["path"], f["start"]["line"], f["check_id"].split(".")[-1],
                " ".join(f["extra"]["message"].split())[:400])

def cf_checks(path, jar):
    with open(path, encoding="utf-8-sig", errors="replace") as h:
        text = re.sub(r"<!---.*?--->", "", h.read(), flags=re.S).lower()
    for tag in ("cfcomponent", "cffunction", "cfif", "cfloop", "cfswitch", "cftry", "cfoutput", "cfquery", "cfscript"):
        opened = sum(not m.endswith("/>") for m in re.findall(rf"<{tag}\b[^>]*>", text))
        closed = len(re.findall(rf"</{tag}\s*>", text))
        if opened != closed:
            add(E, path, 1, "unclosed-tag", f"<{tag}> opened {opened} but closed {closed} time(s).")
    r = run(["java", "-jar", jar, "-file", path, "-q", "-json", "-stdout"])
    try:
        issues = json.loads(r.stdout[r.stdout.index("{"):])["issues"]
    except (ValueError, KeyError):
        problems.append(f"CFLint could not process `{path}`.")
        return
    for issue in issues:
        if issue["severity"] in BLOCKING:
            for loc in issue["locations"]:
                add(E, path, max(loc.get("line", 1), 1), issue["id"],
                    f'{loc["message"]} {loc.get("expression", "")[:150]}')

def syntax():
    files = subprocess.check_output(["git", "diff", "-z", "--name-only", "--diff-filter=ACMR",
                                     f"{BASE}...HEAD"]).decode().split("\0")
    jar = os.environ.get("CFLINT_JAR") or os.path.join(TMP, "cflint.jar")
    if not os.path.exists(jar):
        urllib.request.urlretrieve(CFLINT_URL, jar)
    with open(jar, "rb") as h:
        if hashlib.sha256(h.read()).hexdigest() != CFLINT_SHA:
            raise RuntimeError("CFLint checksum mismatch")
    css = os.path.join(TMP, "stylelint.json")
    with open(css, "w") as h:
        h.write('{"rules":{}}')
    checkers = {
        (".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs"): lambda f: ["npx", "--yes", "esbuild@0.25.0", f, "--log-level=error"],
        (".css",): lambda f: ["npx", "--yes", "stylelint@16.10.0", f, "--config", css],
        (".html", ".htm"): lambda f: ["npx", "--yes", "htmlhint@1.1.4", f, "--rules", "tag-pair,attr-no-duplication,id-unique"],
    }
    for f in filter(None, files):
        print(f"Checking {f}", flush=True)
        ext, name = os.path.splitext(f)[1].lower(), os.path.basename(f).lower()
        try:
            cmd = next((make(f) for exts, make in checkers.items() if ext in exts), None)
            if ext in (".cfm", ".cfc"):
                cf_checks(f, jar)
            elif cmd:
                r = run(cmd)
                if r.returncode:
                    out = re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + r.stderr).strip()
                    add(E, f, 1, "syntax", out[:800])
            elif ext == ".json" and "tsconfig" not in name:
                with open(f, encoding="utf-8-sig") as h:
                    json.load(h)
            elif ext == ".xml":
                xml.dom.minidom.parse(f)
        except Exception as e:
            add(E, f, getattr(e, "lineno", 1) or 1, "syntax", str(e))

def comment(body):
    number, token = os.environ.get("PR_NUMBER"), os.environ.get("GITHUB_TOKEN")
    if not (number and token):
        return
    api = f"https://api.github.com/repos/{os.environ['GITHUB_REPOSITORY']}/issues"
    def call(url, method="GET", data=None):
        req = urllib.request.Request(url, method=method, data=data and json.dumps(data).encode(),
              headers={"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json"})
        with urllib.request.urlopen(req) as r:
            return json.load(r)
    marker = "<!-- code-review -->"
    try:
        old = next((c for c in call(f"{api}/{number}/comments?per_page=100")
                    if c["user"]["type"] == "Bot" and c["body"].startswith(marker)), None)
        data = {"body": f"{marker}\n{body}"[:60000]}
        if old:
            call(f"{api}/comments/{old['id']}", "PATCH", data)
        else:
            call(f"{api}/{number}/comments", "POST", data)
    except Exception as e:
        print(f"::warning::Could not post the PR comment: {e}")

for step in [semgrep] + ([syntax] if BASE else []):
    try:
        step()
    except Exception as e:
        problems.append(f"{step.__name__} check failed to run: {e}")
for var, label in (("SECRETS_RESULT", "Secret scan"), ("TRIVY_RESULT", "Dependency and config scan")):
    if os.environ.get(var) == "failure":
        problems.append(f"{label} failed. See the workflow log.")

failed = bool(errors or problems)
report = f"## {'❌ Changes required' if failed else '✅ Review passed'}\n{len(errors)} blocking, {len(notes)} to review\n"
for title, items in (("Failed checks", problems), ("🔴 Fix before merge", errors), ("🟡 Please review", notes)):
    if items:
        report += f"\n### {title}\n" + "".join(f"- {i}\n" for i in items[:50])
print(report)
comment(report)
sys.exit(1 if failed else 0)