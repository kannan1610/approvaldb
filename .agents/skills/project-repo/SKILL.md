---
name: project-repo
description: >-
  Architecture, tech stack, directory layout, authentication, and Playwright testing
  conventions for the Workflow Approval Management System (ColdFusion + FW/1 backend
  and React + Vite frontend). Read this before analyzing diffs or writing Playwright tests.
---

# Project Repository Guide (`FlowApprove`)

## 1. Tech Stack & Architecture

- **Backend**: Adobe ColdFusion (CFML) + FW/1 (`framework/fw1`) + DI/1 + Microsoft SQL Server (`WorkflowApprovalDB`).
  - Stateless REST API (`this.sessionManagement = false`, `this.setClientCookies = false`).
  - Entry point: `index.cfm` + `Application.cfc`.
  - CORS allowed origins in `config/settings.cfm`: `localhost:5173`, `127.0.0.1:5173`, `localhost:3000`, `localhost:8500`.
- **Frontend**: React 18 + Vite 5 + React Router DOM v6 (`frontend/`).
  - Runs on `http://localhost:5173` (`strictPort: true` in `frontend/vite.config.js`).
  - Calls ColdFusion API via `VITE_API_BASE_URL` (`http://localhost:8500/git%20implementation%20test/index.cfm`).
- **E2E Testing**: `@playwright/test` (`frontend/playwright.config.js`).

## 2. Environment & URLs

Configured in `frontend/.env`:
- **Frontend (`CF_BASE_URL`)**: `http://localhost:5173`
- **Backend (`CF_BACKEND_URL`)**: `http://localhost:8500/git%20implementation%20test/`
- **API Base (`VITE_API_BASE_URL`)**: `http://localhost:8500/git%20implementation%20test/index.cfm`

## 3. Repository Layout

### Backend (Root)
- `Application.cfc` — FW/1 config, DI/1 bean declarations, CORS headers, `AuthenticationMiddleware` hook, global `onError`.
- `config/` — `constants.cfm`, `database.cfm`, `settings.cfm`, `routes.cfm` (all `/api/v1/*` routes).
- `controllers/api/` — `auth.cfc`, `users.cfc`, `requests.cfc`, `approvals.cfc`, `reports.cfc`.
- `services/` — `AuthService.cfc`, `UserService.cfc`, `RequestService.cfc`, `ApprovalService.cfc`, `ReportService.cfc`, `AuditService.cfc`.
- `models/` — `UserModel.cfc`, `RoleModel.cfc`, `WorkflowModel.cfc`, `RequestModel.cfc`, `ApprovalModel.cfc`, `ReportModel.cfc`, `AuditModel.cfc`.
- `middleware/` — `AuthenticationMiddleware.cfc`, `AuthorizationMiddleware.cfc`, `ExceptionHandler.cfc`.
- `utils/` — `JWTUtility.cfc`, `PasswordUtility.cfc`, `ResponseHandler.cfc`, `ValidationHelper.cfc`, `DateUtility.cfc`.
- `database/` — SQL Server schema/seed scripts (`install_all.sql`).

### Frontend (`frontend/`)
- `src/App.jsx` — React Router routes and `ProtectedRoute` wrappers.
- `src/context/AuthContext.jsx` — Auth state, `login()`, `logout()`, `hasPermission()`, `hasRole()`.
- `src/api/` — `client.js` (token storage + auto-refresh), `auth.js`, `users.js`, `requests.js`, `approvals.js`, `reports.js`.
- `src/components/` — `Layout.jsx` (sidebar + topbar + API health indicator), `ProtectedRoute.jsx`, `Modal.jsx`, `StatusBadge.jsx`.
- `src/pages/` — `LoginPage.jsx`, `DashboardPage.jsx`, `RequestsPage.jsx`, `ApprovalsPage.jsx`, `WorkflowsPage.jsx`, `UsersPage.jsx`, `ReportsPage.jsx`.
- `tests/generated/` — Auto-generated post-commit Playwright specs (`gen-<short>-*.spec.ts` / `.spec.js`).
- `tests/regression/` — Curated regression Playwright specs.
- `e2e/login-and-create-request.mjs` — Legacy standalone Playwright script (reference for selectors).

## 4. Authentication & RBAC

- **JWT Auth**: Login via `POST /api/v1/auth/login` returns `accessToken`, `refreshToken`, and `user` (`roles`, `permissions`).
- **Default Dev Admin**: `admin@workflow.local` / `Admin@123`.
- **RBAC**: Routes and UI elements check permissions via `hasPermission(perm)` (e.g. `USER_VIEW` gates `/users` and the "Users & Roles" nav link).
- **Protected Routes**: Unauthenticated visits to `/` or any child route redirect to `/login`.

## 5. Playwright Test Conventions

1. Import from `@playwright/test`: `import { test, expect } from '@playwright/test';`.
2. Use relative paths (`await page.goto('/login')`) so `baseURL` (`CF_BASE_URL`) from `frontend/playwright.config.js` applies.
3. For authenticated tests, sign in via `/login`:
   - Fill `#email` and `#password`, click `button[type="submit"]`.
   - Wait for URL to leave `/login` and `text=Welcome back` to appear on the dashboard.
4. Place generated specs in `frontend/tests/generated/` using the exact prefix provided in the run prompt (e.g. `gen-<short>-<feature>.spec.ts`).
5. Inspect existing files in `frontend/tests/` before writing new tests to avoid duplicates.
6. **Never edit application source files** (`controllers/`, `services/`, `models/`, `frontend/src/`, etc.) during test generation.
