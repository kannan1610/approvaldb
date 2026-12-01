---
name: project-routes
description: >-
  Complete map of frontend React routes, backend ColdFusion FW/1 REST API endpoints,
  UI selectors, and changed-file-to-route impact mapping for Playwright test generation.
---

# Project Routes & Impact Map

## 1. Frontend Routes (`frontend/src/App.jsx`)

All routes except `/login` are wrapped in `<ProtectedRoute>` + `<Layout>` (sidebar + topbar). Unknown routes redirect to `/`.

| Route | Auth / Permission | Page Component | Nav Link | Key UI Elements & Selectors |
| :--- | :--- | :--- | :--- | :--- |
| `/login` | Public | `LoginPage.jsx` | — | `#email`, `#password`, `button[type="submit"]` ("Sign In"), `.alert.alert-error` |
| `/` | Authenticated | `DashboardPage.jsx` | `a[href="/"]` | `h1.page-title` ("Welcome back, ..."), `h2` ("Recent Approval Requests") |
| `/requests` | Authenticated | `RequestsPage.jsx` | `a[href="/requests"]` | `h1.page-title` ("Requests"), `button:has-text("New Request")`, search `input[placeholder*="Search request"]`, `#request-form` (`select`, `input[placeholder*="Annual Leave"]`, `textarea`, `button[type="submit"][form="request-form"]`) |
| `/approvals` | Authenticated | `ApprovalsPage.jsx` | `a[href="/approvals"]` | `h1.page-title` ("Approvals"), Pending/Completed tab buttons, Approve/Reject/Return action buttons, modal `textarea[placeholder*="Add approval comments"]` |
| `/workflows` | Authenticated | `WorkflowsPage.jsx` | `a[href="/workflows"]` | `h1.page-title` ("Workflows") |
| `/users` | `USER_VIEW` | `UsersPage.jsx` | `a[href="/users"]` | `h1.page-title` ("Users & Roles"), create user button, search `input[placeholder*="Search name, email"]`, `#user-form` (`input[placeholder="EMP-0002"]`, `button[type="submit"][form="user-form"]`), roles modal |
| `/reports` | Authenticated | `ReportsPage.jsx` | `a[href="/reports"]` | `h1.page-title` ("Reports & Audit"), `h2` ("Approval Resolution Summary"), `h2` ("System Audit Trail"), pagination buttons |

### Layout Shell (`frontend/src/components/Layout.jsx`)
- Sidebar API health indicator: `API: Connected` / `API: Unreachable` (calls `GET /api/v1/health`).
- Topbar logout button: `button:has-text("Logout")` (navigates to `/login`).

---

## 2. Backend REST API Routes (`config/routes.cfm`)

Base URL: `${VITE_API_BASE_URL}` (`http://localhost:8500/git%20implementation%20test/index.cfm`).

### Health & Auth (`controllers/api/auth.cfc` | `frontend/src/api/auth.js`)
- `GET /api/v1/health` → `/auth/health` (public health check)
- `POST /api/v1/auth/login` → `/auth/login`
- `POST /api/v1/auth/refresh` → `/auth/refresh`
- `POST /api/v1/auth/logout` → `/auth/logout`
- `GET /api/v1/auth/me` → `/auth/me`
- `OPTIONS /api/v1/*` → `/auth/preflight`

### Users & Roles (`controllers/api/users.cfc` | `frontend/src/api/users.js`)
- `GET /api/v1/users` → `/users/index`
- `POST /api/v1/users` → `/users/create`
- `GET /api/v1/users/:id` → `/users/show/id/:id`
- `PUT /api/v1/users/:id` → `/users/update/id/:id`
- `DELETE /api/v1/users/:id` → `/users/deactivate/id/:id`
- `PUT /api/v1/users/:id/roles` → `/users/assignRoles/id/:id`

### Workflows & Requests (`controllers/api/requests.cfc` | `frontend/src/api/requests.js`)
- `GET /api/v1/workflows/published` → `/requests/publishedWorkflows`
- `GET /api/v1/requests` → `/requests/index`
- `POST /api/v1/requests` → `/requests/create`
- `GET /api/v1/requests/:id` → `/requests/show/id/:id`
- `POST /api/v1/requests/:id/cancel` → `/requests/cancel/id/:id`

### Approvals (`controllers/api/approvals.cfc` | `frontend/src/api/approvals.js`)
- `GET /api/v1/approvals/pending` → `/approvals/pending`
- `GET /api/v1/approvals/completed` → `/approvals/completed`
- `POST /api/v1/approvals/:id/approve` → `/approvals/approve/id/:id`
- `POST /api/v1/approvals/:id/reject` → `/approvals/reject/id/:id`
- `POST /api/v1/approvals/:id/return` → `/approvals/returnRequest/id/:id`

### Reports & Audit (`controllers/api/reports.cfc` | `frontend/src/api/reports.js`)
- `GET /api/v1/reports/approvals` → `/reports/approvals`
- `GET /api/v1/reports/audit` → `/reports/audit`

---

## 3. Changed-File to Route Impact Mapping

When generating Playwright tests from `changes.diff`, target the affected routes below:

| Changed Files | Affected Frontend Route(s) | Recommended Test Focus |
| :--- | :--- | :--- |
| `auth.cfc`, `AuthService.cfc`, `AuthenticationMiddleware.cfc`, `JWTUtility.cfc`, `LoginPage.jsx`, `AuthContext.jsx`, `auth.js`, `client.js` | `/login`, `/` | Sign-in, invalid credentials error, redirect when unauthenticated, logout |
| `requests.cfc`, `RequestService.cfc`, `RequestModel.cfc`, `WorkflowModel.cfc`, `RequestsPage.jsx`, `WorkflowsPage.jsx`, `requests.js` | `/requests`, `/workflows`, `/` | List/filter requests, create request via `#request-form`, cancel request, published workflows list |
| `approvals.cfc`, `ApprovalService.cfc`, `ApprovalModel.cfc`, `ApprovalsPage.jsx`, `approvals.js` | `/approvals` | Switch Pending/Completed tabs, approve/reject/return modal with comments |
| `users.cfc`, `UserService.cfc`, `UserModel.cfc`, `RoleModel.cfc`, `AuthorizationMiddleware.cfc`, `UsersPage.jsx`, `users.js` | `/users` | Search/filter users, create/edit user via `#user-form`, assign roles, deactivate user |
| `reports.cfc`, `ReportService.cfc`, `ReportModel.cfc`, `AuditService.cfc`, `AuditModel.cfc`, `ReportsPage.jsx`, `reports.js` | `/reports` | Approval summary table, audit trail table & pagination |
| `Application.cfc`, `config/routes.cfm`, `config/settings.cfm`, `Layout.jsx`, `App.jsx`, `ProtectedRoute.jsx` | `/`, `/login`, navigation | API health indicator (`API: Connected`), sidebar navigation, protected route guards |
