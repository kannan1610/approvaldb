# Sync Routes & Skills for New or Modified Functionality

New or modified backend/frontend source file(s) were staged for commit in the **Workflow Approval Management System** (`FlowApprove`).
Your job is to check whether the new files or modifications introduce **new functionality** (or change existing routes, endpoints, UI fields, selectors, or behaviors) and keep the project skills and route mappings in sync so Playwright test generation and regression testing work seamlessly.

## Instructions

1. Inspect each newly added file and the staged diff (`.automation/runs/.pre-commit-sync/staged.diff`, if present) for modified files listed in **Staged Files Context** below.
2. Determine if any added or modified file introduces **new functionality** or changes documented routes, endpoints, UI fields/selectors, or user flows:
   - If a modified file only contains trivial edits (formatting, comments, or internal bug fixes that do not add functionality or change routes/endpoints/UI selectors), leave the skill files untouched.
3. When new functionality or route/UI changes are present, update the relevant skills:
   - **`.agents/skills/project-repo/SKILL.md`**: Add any new controllers, services, models, middleware, utils, frontend pages, components, or API modules to **Section 3. Repository Layout**, and update any affected architecture/feature notes.
   - **`.agents/skills/project-routes/SKILL.md`**:
     - If a new frontend page (`frontend/src/pages/*.jsx`) or new UI section/fields/modals were added or updated, update its route, auth/permission, component name, nav link, and key UI selectors in **Section 1. Frontend Routes**.
     - If a new backend controller (`controllers/api/*.cfc`) or endpoint was added or updated, update its `/api/v1/*` routes in **Section 2. Backend REST API Routes**.
     - Add or update the corresponding row in **Section 3. Changed-File to Route Impact Mapping** so post-commit test generation knows which routes and selectors to test.
   - **`.agents/skills/ui-breakpoint-testing/SKILL.md`**: Update only if new UI plugin usage or breakpoint-specific layout rules were introduced.
4. Wire missing routes only for newly added files if clearly needed and not already present:
   - For a new `controllers/api/<name>.cfc`: check `config/routes.cfm` and add any missing `/api/v1/<name>` route mappings matching existing conventions.
   - For a new `frontend/src/pages/<Name>Page.jsx`: check `frontend/src/App.jsx` (and `frontend/src/components/Layout.jsx` if a nav link is needed) and add the `<Route>` inside `<ProtectedRoute>` / `<Layout>` if not already routed.
5. Keep all existing content, formatting, and unrelated sections intact. Do **not** run `git commit`, `git add`, or Playwright tests, and exit immediately when done.
