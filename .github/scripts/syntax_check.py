#!/usr/bin/env python3
"""Check files changed in a PR. Exit 1 on any error and write report.md."""
import json, os, re, subprocess, sys, tempfile, xml.dom.minidom

base = os.environ["BASE_SHA"]
jar = os.environ["CFLINT_JAR"]
files = subprocess.check_output(
    ["git", "diff", "-z", "--name-only", "--diff-filter=ACMR", f"{base}...HEAD"]
).decode().split("\0")

errors, skipped = [], []

def add(path, message, line=1):
    errors.append((path, line, message))
    safe = message.replace("%", "%25").replace("\r", "").replace("\n", "%0A")
    print(f"::error file={path},line={line}::{safe}")

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL)

def tool(path, cmd):
    r = run(cmd)
    if r.returncode:
        out = re.sub(r"\x1b\[[0-9;]*m", "", (r.stdout + r.stderr)).strip()
        m = re.search(r":(\d+):\d+|^\s*(\d+):\d+|\bL(\d+) ", out, re.M)
        line = int(next(g for g in m.groups() if g)) if m else 1
        add(path, out[:1500] or "Checker failed", line)

BLOCKS = ("cfcomponent", "cffunction", "cfif", "cfloop", "cfswitch", "cftry", "cfoutput", "cfquery")

def cf_tags(path):
    # CFLint does not report unclosed CFML block tags, so count them here.
    with open(path, encoding="utf-8-sig", errors="replace") as h:
        text = re.sub(r"<!---.*?--->", "", h.read(), flags=re.S).lower()
    for tag in BLOCKS:
        opened = sum(not m.endswith("/>") for m in re.findall(rf"<{tag}\b[^>]*>", text))
        closed = len(re.findall(rf"</{tag}\s*>", text))
        if opened != closed:
            add(path, f"<{tag}> opened {opened} time(s) but closed {closed} time(s)")

def cflint(path):
    r = run(["java", "-jar", jar, "-file", path, "-q", "-json", "-stdout"])
    try:
        issues = json.loads(r.stdout[r.stdout.index("{"):])["issues"]
    except (ValueError, KeyError):
        add(path, "CFLint could not process this file: " + r.stderr[-800:])
        return
    for issue in issues:
        if issue["severity"] in ("FATAL", "CRITICAL", "ERROR"):
            for loc in issue["locations"]:
                add(path, f'{issue["id"]}: {loc["message"]} {loc.get("expression", "")[:200]}',
                    max(loc.get("line", 1), 1))

with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as cfg:
    cfg.write('{"rules":{}}')

for f in filter(None, files):
    print(f"Checking {f}", flush=True)
    ext = os.path.splitext(f)[1].lower()
    name = os.path.basename(f).lower()
    try:
        if ext in (".cfm", ".cfc"):
            cf_tags(f)
            cflint(f)
        elif ext in (".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs"):
            tool(f, ["npx", "--yes", "esbuild@0.25.0", f, "--log-level=error"])
        elif ext == ".css":
            tool(f, ["npx", "--yes", "stylelint@16.10.0", f, "--config", cfg.name])
        elif ext in (".html", ".htm"):
            tool(f, ["npx", "--yes", "htmlhint@1.1.4", f, "--rules",
                     "tag-pair,attr-no-duplication,id-unique,spec-char-escape"])
        elif ext == ".json" and "tsconfig" not in name:
            with open(f, encoding="utf-8-sig") as h:
                json.load(h)
        elif ext == ".xml":
            xml.dom.minidom.parse(f)
        else:
            skipped.append(f)
    except Exception as e:
        add(f, str(e), getattr(e, "lineno", 1))

with open("report.md", "w", encoding="utf-8") as out:
    if errors:
        out.write(f"## ❌ Review notes: {len(errors)} error(s)\nFix these before merging.\n\n")
        for path, line, msg in errors[:50]:
            out.write(f"**`{path}` line {line}**\n~~~\n{msg}\n~~~\n")
    else:
        out.write("## ✅ Syntax check passed\n")
    if skipped:
        out.write("\nNot checked (no checker for this type): " + ", ".join(f"`{s}`" for s in skipped[:30]) + "\n")

sys.exit(1 if errors else 0)