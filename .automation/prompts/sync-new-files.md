# Sync Routes & Skills for Newly Added Files

New backend or frontend source file(s) were staged for commit in the **Workflow Approval Management System** (`FlowApprove`).
Your job is to keep routes, skills, and related testing metadata in sync so Playwright test generation and regression testing work seamlessly.

## Instructions

1. Inspect each newly added file listed in **New Files Context** below.
2. Update `.agents/skills/project-repo/SKILL.md`:
   - Add any new controllers, services, models, middleware, utils, frontend pages, components, or API modules to **Section 3. Repository Layout**.
3. Update `.agents/skills/project-routes/SKILL.md`:
   - If a new frontend page (`frontend/src/pages/*.jsx`) was added, add its route, auth/permission, component name, nav link, and key UI selectors to **Section 1. Frontend Routes**.
   - If a new backend controller (`controllers/api/*.cfc`) or endpoint was added, add its `/api/v1/*` routes to **Section 2. Backend REST API Routes**.
   - Add or update the corresponding row in **Section 3. Changed-File to Route Impact Mapping** so post-commit test generation knows which routes and selectors to test.
4. Wire missing routes only if clearly needed and not already present:
   - For a new `controllers/api/<name>.cfc`: check `config/routes.cfm` and add any missing `/api/v1/<name>` route mappings matching existing conventions.
   - For a new `frontend/src/pages/<Name>Page.jsx`: check `frontend/src/App.jsx` (and `frontend/src/components/Layout.jsx` if a nav link is needed) and add the `<Route>` inside `<ProtectedRoute>` / `<Layout>` if not already routed.
5. Keep all existing content, formatting, and unrelated sections intact. Do **not** run `git commit`, `git add`, or Playwright tests, and exit immediately when done.
