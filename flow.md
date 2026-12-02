# Post-Commit Automation Setup & Flow Guide

This document describes the architecture, end-to-end execution flow, setup instructions, configuration reference, and troubleshooting steps for the automated **Post-Commit Playwright Test Generation & Reporting** pipeline (and its companion **Pre-Commit Sync** hook) in the Workflow Approval Management System (`FlowApprove`).

---

## 1. Overview

Whenever a developer creates a Git commit, the automation pipeline:

1. **Pre-commit (`pre-commit-sync.ps1`)**: Detects newly added source files staged for commit and uses the `agy` CLI to keep `.agents/skills/` and routing files (`config/routes.cfm`, `frontend/src/App.jsx`, `frontend/src/components/Layout.jsx`) synchronized before the commit is finalized.
2. **Post-commit (`post-commit.ps1`)**: Spawns a detached background PowerShell process so `git commit` returns immediately, analyzes the committed diff, invokes the `agy` CLI to generate a Playwright E2E test (plus a lightweight regression-check subagent), executes both generated and regression test suites against the running application, and bundles an HTML/JSON/Markdown report under `test-reports/`.

> **Note:** Both Git hooks always exit with code `0` so automation failures never block local Git commits.

---

## 2. Architecture & File Inventory

| Component | Path | Purpose |
| :--- | :--- | :--- |
| Hook installer | [install-hook.ps1](file:///.automation/scripts/install-hook.ps1) | Writes `.git/hooks/post-commit` and `.git/hooks/pre-commit` |
| Pre-commit hook | `.git/hooks/pre-commit` | Invokes `pre-commit-sync.ps1` |
| Post-commit hook | `.git/hooks/post-commit` | Invokes `post-commit.ps1` |
| Central config | [automation.json](file:///.automation/automation.json) | Extensions, ignored folders, timeouts, URLs, and directories |
| Pre-commit script | [pre-commit-sync.ps1](file:///.automation/scripts/pre-commit-sync.ps1) | Syncs skills and routes when new source files are staged |
| Post-commit orchestrator | [post-commit.ps1](file:///.automation/scripts/post-commit.ps1) | Diff analysis, prompt assembly, AI invocation, test execution, and report bundling |
| AI runner | [invoke-ai.ps1](file:///.automation/scripts/invoke-ai.ps1) | Executes `agy` CLI with timeout and status tracking |
| Playwright runner | [run-tests.ps1](file:///.automation/scripts/run-tests.ps1) | Checks target URL availability and runs Playwright suites |
| Test-gen prompt | [generate-tests.md](file:///.automation/prompts/generate-tests.md) | Base prompt and guardrails for post-commit Playwright test generation |
| Pre-commit prompt | [sync-new-files.md](file:///.automation/prompts/sync-new-files.md) | Base prompt for syncing routes and `.agents/skills/` on new files |
| Agent skills | `.agents/skills/` | `project-repo`, `project-routes`, and `ui-breakpoint-testing` skill references |
| Playwright config | [playwright.config.js](file:///playwright.config.js) | Playwright settings, `.env` loader, Chrome channel, and reporters |
| NPM manifest | [package.json](file:///package.json) | `@playwright/test` dependency and `test:e2e` script |
| Generated specs | `tests/generated/` | AI-generated commit-specific specs (`gen-<shortHash>-<feature>.spec.ts`) |
| Regression specs | `tests/regression/` | Core regression suite (e.g., `reg-existing-flows.spec.ts`) |
| Run artifacts | `.automation/runs/<hash>/` | Per-commit logs, diff, prompt, raw outputs, and JSON statuses (gitignored) |
| Report bundles | `test-reports/<yyyy-MM-dd>-<shortHash>/` | Shareable HTML summary, Playwright HTML report, and copied test cases (gitignored) |

---

## 3. End-to-End Flow

### 3.1 Visual Flow Diagram

```mermaid
flowchart TD
    A["Developer runs git commit"] --> B[".git/hooks/pre-commit"]
    B --> C["pre-commit-sync.ps1: Check staged added files"]
    C -->|"New relevant files"| D["Invoke agy CLI with sync-new-files.md"]
    D --> E["git add updated skills, routes, App.jsx, Layout.jsx"]
    C -->|"No new relevant files"| F["Commit proceeds"]
    E --> F

    F --> G[".git/hooks/post-commit"]
    G --> H["post-commit.ps1"]
    H -->|"runInBackground = true"| I["Spawn hidden background PowerShell child and exit 0"]
    I --> J{"result.json exists and not -Force?"}
    J -->|"Yes"| Z["Exit 0 (already processed)"]
    J -->|"No"| K{"Active .lock within lockStaleMinutes?"}
    K -->|"Yes"| Z
    K -->|"No"| L["Acquire .automation/runs/.lock"]

    L --> M["git diff --name-status against parent commit"]
    M --> N{"Any relevant non-ignored files?"}
    N -->|"No"| O["Write no-relevant-changes result.json & summary.md"]
    O --> Z2["Release .lock and exit 0"]

    N -->|"Yes"| P["Write changes.diff (capped at maxDiffKB) & prompt.md"]
    P --> Q["invoke-ai.ps1 -> agy CLI"]
    Q --> R["AI writes tests/generated/gen-shortHash-feature.spec.ts & ai-notes.md"]
    R --> S["AI invokes Regression Flow Checker subagent -> tests/regression/"]
    S --> T["Detect new/updated .spec files & check git status safety warnings"]

    T --> U{"AI completed & generatedTests > 0?"}
    U -->|"Yes"| V["run-tests.ps1 (label: generated)"]
    U -->|"No"| W{"runRegressionAfterGeneration?"}
    V --> W
    W -->|"Yes & regression specs exist"| X["run-tests.ps1 (label: regression)"]
    W -->|"No / none found"| Y["Aggregate finalStatus -> result.json & summary.md"]
    X --> Y

    Y --> AA["Bundle artifacts into test-reports/yyyy-MM-dd-shortHash/"]
    AA --> AB{"openReportInBrowser?"}
    AB -->|"Yes"| AC["Open index.html in default browser"]
    AB -->|"No"| Z2
    AC --> Z2
```

### 3.2 Stage-by-Stage Breakdown

#### Stage 0: Pre-Commit Routes & Skills Sync (`pre-commit-sync.ps1`)
1. Runs `git diff --cached --name-only --diff-filter=A` to find newly added staged files.
2. Filters out files in `ignoredFolders` and keeps only files matching `relevantExtensions`.
3. If any new source files are found and `agy` is on `PATH`:
   - Builds `.automation/runs/.pre-commit-sync/prompt.md` from [sync-new-files.md](file:///.automation/prompts/sync-new-files.md) plus the list of new files.
   - Runs `agy -p "<instruction>" --effort low --disable-slash-commands --output-format text --dangerously-skip-permissions` with a 180-second timeout.
   - Stages any modifications made to:
     - `.agents/skills/project-routes/SKILL.md`
     - `.agents/skills/project-repo/SKILL.md`
     - `config/routes.cfm`
     - `frontend/src/App.jsx`
     - `frontend/src/components/Layout.jsx`

#### Stage 1: Post-Commit Trigger & Background Spawn (`post-commit.ps1`)
1. `.git/hooks/post-commit` invokes `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/post-commit.ps1"`.
2. When `runInBackground` is `true` in `automation.json` and `-IsBackgroundChild` is not set, `post-commit.ps1` resolves `HEAD` to its full commit hash, launches a hidden `powershell.exe` child process with `-Commit <hash> -IsBackgroundChild`, and exits immediately (`exit 0`).

#### Stage 2: Idempotency & Concurrency Lock
1. Checks `.automation/runs/<hash>/result.json`. If it already exists and `-Force` was not passed, the run exits without re-running.
2. Checks `.automation/runs/.lock`. If the lock directory exists and is younger than `lockStaleMinutes` (default `5`), the script exits to prevent overlapping runs. If older, the stale lock is removed.
3. Creates `.automation/runs/.lock` (always removed in the `finally` block) and `.automation/runs/<hash>/`.

#### Stage 3: Diff Extraction & Filtering
1. Resolves the diff base (`<hash>^1`, or Git's empty tree hash `4b825dc642cb6eb9a060e54bf8d69288fbee4904` for an initial commit).
2. Runs `git diff --name-status` and saves the raw output to `changed-files.txt`.
3. Categorizes each file into:
   - **Deleted**: status starts with `D`
   - **Ignored**: path starts with any folder in `ignoredFolders`, or extension is not in `relevantExtensions`
   - **Relevant**: matches `relevantExtensions` and is not in `ignoredFolders`
4. If no relevant files exist, writes `result.json` (`status: "no-relevant-changes"`) and `summary.md`, then exits.
5. Otherwise, writes `changes.diff` for only the relevant files, truncating at `maxDiffKB` (default `120` KB) if exceeded.

#### Stage 4: Prompt Assembly & AI Test Generation (`invoke-ai.ps1`)
1. Snapshots SHA-256 hashes of existing `.spec.ts` / `.spec.js` files in `tests/generated/`.
2. Combines [generate-tests.md](file:///.automation/prompts/generate-tests.md) with a **Run Context** block (commit hash, run folder, diff path, required filename prefix `gen-<shortHash>-`, `maxGeneratedTestsPerCommit`, `ai-notes.md` path, relevant files list, and the commit message wrapped as untrusted data) into `.automation/runs/<hash>/prompt.md`.
3. Calls `invoke-ai.ps1`, which:
   - Verifies `agy` is on `PATH` (otherwise records `ai-cli-missing`).
   - Launches `agy` with stdin closed, `aiTimeoutSeconds` timeout (default `300`s), `--effort low --disable-slash-commands --output-format text --dangerously-skip-permissions`.
   - Captures stdout/stderr to `agent-output.txt` and writes `ai-status.json` (`ai-completed`, `ai-timeout`, `ai-auth-required`, `ai-failed`, or `ai-cli-missing`).
4. Inside the `agy` session (per `generate-tests.md`):
   - Reads `.agents/skills/project-routes/SKILL.md` (and `ui-breakpoint-testing/SKILL.md` if UI/CSS changed) and `changes.diff`.
   - Writes **one** `.spec.ts` file into `tests/generated/gen-<shortHash>-<feature>.spec.ts` (functional tests first, then responsive/UI plugin checks).
   - Invokes one `flash_lite` subagent (`Role: "Regression Flow Checker"`) to verify or update minimal non-duplicative coverage in `tests/regression/reg-existing-flows.spec.ts`.
   - Writes `ai-notes.md` in the run folder.

#### Stage 5: Safety Check & Playwright Execution (`run-tests.ps1`)
1. Compares `tests/generated/` against the pre-AI SHA-256 snapshot to identify created/updated `.spec` files (`generated-tests.txt`).
2. Runs `git status --porcelain` and logs `safetyWarnings` if any uncommitted changes appear outside `.automation/`, `tests/generated/`, or `tests/regression/`.
3. Resolves the target base URL from the environment variable named by `baseUrlEnvVar` (`CF_BASE_URL`) or falls back to `defaultBaseUrl` (`http://localhost:5173`).
4. Runs `run-tests.ps1` for:
   - **`generated`**: if `aiStatus == "ai-completed"` and `generatedTests.Count > 0`.
   - **`regression`**: if `runRegressionAfterGeneration` is `true` and `.spec.ts`/`.spec.js` files exist in `tests/regression/`.
5. Before invoking `npx.cmd playwright test`, `run-tests.ps1` sends a 5-second HTTP probe (`Invoke-WebRequest`) to `BaseUrl`. If unreachable, it skips execution and records `environment-unavailable`.
6. Otherwise, it runs Playwright, copies JSON results (`<label>-results.json`) and HTML reports (`playwright-report-<label>`), and writes `<label>-status.json`.

#### Stage 6: Status Aggregation, Report Bundling & Browser Launch
1. Computes `finalStatus` (`passed`, `no-tests-generated`, `environment-unavailable`, `tests-failed`, `runner-error`, or the AI error status).
2. Writes `.automation/runs/<hash>/result.json` and `summary.md`.
3. Creates a bundle under `test-reports/<yyyy-MM-dd>-<shortHash>/` containing:
   - `index.html` (summary card, "What Was Done", "What Is Missing / Needs Attention", "AI Notes", and link to Playwright HTML report)
   - `summary.md`, `result.json`, `ai-notes.md`, `generated-output.txt`, `generated-results.json` (when present)
   - `test-cases/` (copies of generated `.spec` files)
   - `playwright-report/` (full Playwright HTML report for generated tests)
4. If `openReportInBrowser` is `true`, opens `test-reports/<yyyy-MM-dd>-<shortHash>/index.html` with `Start-Process`.

---

## 4. Prerequisites

Ensure the following are installed and available on the machine before setting up the hooks:

- **Windows OS** with **PowerShell** (`powershell.exe` available on `PATH`).
- **Git** initialized in the repository root.
- **Node.js & npm** (for `@playwright/test`).
- **Google Chrome** installed locally (as [playwright.config.js](file:///playwright.config.js) targets `browserName: 'chromium'` with `channel: 'chrome'` and `headless: false`).
- **Antigravity CLI (`agy`)** installed, available on `PATH`, and authenticated.
- **Running Application**:
  - ColdFusion + SQL Server backend (see [README.md](file:///README.md)).
  - React + Vite frontend dev server (default `http://localhost:5173`).

---

## 5. Step-by-Step Setup

### Step 1: Install Node & Playwright Dependencies

From the repository root:

```powershell
npm install
```

Verify Playwright is available:

```powershell
npx playwright --version
```

### Step 2: Verify `agy` CLI Availability & Authentication

Confirm `agy` is on `PATH` and signed in:

```powershell
Get-Command agy
```

If `agy` is not on `PATH` or not authenticated, the post-commit run will record `ai-cli-missing` or `ai-auth-required` in `ai-status.json`.

### Step 3: Install Git Hooks

Run the hook installer script from the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/install-hook.ps1"
```

Expected output:

```text
Installed post-commit hook at: <repo>\.git\hooks\post-commit
Installed pre-commit hook at: <repo>\.git\hooks\pre-commit
```

This writes UTF-8 (no BOM) hook scripts into `.git/hooks/post-commit` and `.git/hooks/pre-commit`.

### Step 4: Configure Base URL (Optional)

By default, `automation.json` and `playwright.config.js` target `http://localhost:5173`. To override this:

- Set the `CF_BASE_URL` environment variable, **or**
- Add `CF_BASE_URL=...` (and optionally `CF_BACKEND_URL=...`) to `.env` or `frontend/.env` (automatically loaded by [playwright.config.js](file:///playwright.config.js)).

### Step 5: Start the Application & Make a Test Commit

1. Ensure the ColdFusion backend and frontend (`http://localhost:5173`) are running.
2. Stage and commit a change to a tracked source file (e.g., `.jsx`, `.cfc`, `.css`).
3. `git commit` will return immediately; within a few minutes (depending on AI generation and test execution), the report will open in your browser and be saved under `test-reports/<yyyy-MM-dd>-<shortHash>/`.

---

## 6. Configuration Reference (`.automation/automation.json`)

| Key | Default | Description |
| :--- | :--- | :--- |
| `relevantExtensions` | `[".cfm", ".cfc", ".js", ".jsx", ".ts", ".tsx", ".css"]` | File extensions that trigger pre-commit sync and post-commit test generation |
| `ignoredFolders` | `[".git", ".automation", ".agents", "node_modules", "frontend/node_modules", "frontend/dist", "playwright-report", "test-results", "tests/generated", "test-reports", "logs", "uploads", "framework", "database", "postman"]` | Directory prefixes excluded from diff analysis and pre-commit sync |
| `maxDiffKB` | `120` | Maximum size (in KB) of `changes.diff` before truncation |
| `maxGeneratedTestsPerCommit` | `3` | Guidance limit passed to the AI prompt per commit |
| `runInBackground` | `true` | Spawns a hidden background PowerShell process so `git commit` does not block |
| `lockStaleMinutes` | `5` | Age threshold after which `.automation/runs/.lock` is treated as stale and removed |
| `aiTimeoutSeconds` | `300` | Maximum wait time (seconds) for `agy` during post-commit test generation |
| `runRegressionAfterGeneration` | `true` | Runs `tests/regression/*.spec.*` after generated tests complete |
| `baseUrlEnvVar` | `"CF_BASE_URL"` | Environment variable checked for the target app URL |
| `defaultBaseUrl` | `"http://localhost:5173"` | Fallback URL if `CF_BASE_URL` is not set |
| `playwrightDir` | `"."` | Directory where `playwright.config.js` and `package.json` reside |
| `generatedTestsDir` | `"tests/generated"` | Output directory for commit-generated Playwright specs |
| `regressionTestsDir` | `"tests/regression"` | Directory containing regression Playwright specs |
| `reportsRootDir` | `"test-reports"` | Root directory for bundled commit report folders |
| `openReportInBrowser` | `true` | Automatically opens `test-reports/<date>-<shortHash>/index.html` when done |

---

## 7. Manual Execution & Re-running

### Re-run Automation for a Specific Commit

Because runs are idempotent per commit hash, pass `-Force` to re-run an already-processed commit:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/post-commit.ps1" -Commit HEAD -Force
```

To run synchronously in the foreground (useful for debugging):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".automation/scripts/post-commit.ps1" -Commit HEAD -Force -IsBackgroundChild
```

### Run Playwright Tests Manually

```powershell
# Run all Playwright tests
npm run test:e2e

# Run only generated tests or a specific file
npx playwright test tests/generated/

# Run only regression tests
npx playwright test tests/regression/
```

---

## 8. Run Artifacts & Status Values

### Per-Run Directory (`.automation/runs/<commitHash>/`)

- `log.txt` — Timestamped execution log
- `changed-files.txt` — Output of `git diff --name-status`
- `changes.diff` — Filtered diff of relevant files
- `prompt.md` — Full prompt sent to `agy`
- `agent-output.txt` — Combined stdout/stderr from `agy`
- `ai-status.json` — AI execution status
- `ai-notes.md` — AI summary of targeted routes and created/updated tests
- `generated-tests.txt` — List of `.spec` files created or updated in `tests/generated/`
- `generated-status.json`, `generated-output.txt`, `generated-results.json`, `playwright-report-generated/`
- `regression-status.json`, `regression-output.txt`, `regression-results.json`, `playwright-report-regression/`
- `result.json` — Consolidated machine-readable run result
- `summary.md` — Markdown summary

### Status Values

- **`aiStatus.status`**: `ai-completed`, `ai-cli-missing`, `ai-auth-required`, `ai-timeout`, `ai-failed`
- **`generatedRun.status` / `regressionRun.status`**: `passed`, `tests-failed`, `environment-unavailable`, `runner-error`
- **`finalStatus`**: `no-relevant-changes`, `passed`, `no-tests-generated`, `environment-unavailable`, `tests-failed`, `runner-error`, or the non-completed `aiStatus.status`

---

## 9. Guardrails & Git Hygiene

- **Untrusted Commit Messages**: Commit messages are fenced and explicitly marked as untrusted data in `prompt.md`.
- **Source Protection**: `generate-tests.md` prohibits editing application source files, running `git commit`, modifying `.git/`, or starting background servers. `post-commit.ps1` also records `safetyWarnings` if uncommitted changes appear outside `.automation/`, `tests/generated/`, and `tests/regression/`.
- **Gitignore**: [.gitignore](file:///.gitignore) excludes `.automation/runs/`, `test-reports/`, `playwright-report/`, and `test-results/` so runtime artifacts are never committed.

---

## 10. Troubleshooting

| Symptom / Status | Likely Cause | Resolution |
| :--- | :--- | :--- |
| `ai-cli-missing` | `agy` is not on `PATH` | Install `agy` CLI and ensure its directory is in system/user `PATH`, then re-run with `-Force` |
| `ai-auth-required` | `agy` session is not authenticated | Sign in to `agy` interactively and re-run with `-Force` |
| `ai-timeout` | `agy` exceeded `aiTimeoutSeconds` (`300`s) | Inspect `agent-output.txt` in `.automation/runs/<hash>/`; increase `aiTimeoutSeconds` in `automation.json` if needed |
| `environment-unavailable` | Target app at `CF_BASE_URL` / `http://localhost:5173` was not running | Start the frontend and ColdFusion backend, then re-run `post-commit.ps1 -Commit <hash> -Force` |
| `no-relevant-changes` | Only ignored folders or non-source extensions changed | Expected behavior; check `changed-files.txt` and `relevantExtensions` / `ignoredFolders` in `automation.json` |
| Post-commit exits immediately without creating a run | `.automation/runs/.lock` is active from another run, or `result.json` already exists | Wait for the active run (or wait `lockStaleMinutes`), or pass `-Force` if `result.json` already exists |
| Playwright fails to launch browser | Google Chrome is missing or Playwright cannot find `channel: 'chrome'` | Install Google Chrome or adjust `projects` in `playwright.config.js` |
