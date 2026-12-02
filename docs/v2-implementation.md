# FlowApprove — Version 2 (v2) Implementation Specification

> **Scope**: Enhancements and new capabilities built on top of the existing v1 ColdFusion (FW/1 + DI/1) REST API, SQL Server (`WorkflowApprovalDB`), and React 18 + Vite frontend.

---

## 1. Current v1 Baseline (What Already Exists)

| Area | Current v1 State |
| :--- | :--- |
| **Auth & RBAC** | JWT access/refresh tokens (`auth.cfc`), role/permission guards (`WORKFLOW_CREATE`, `WORKFLOW_UPDATE`, `REQUEST_CREATE`, `REQUEST_VIEW`, `REQUEST_CANCEL`, `APPROVAL_ACTION`, `REPORT_VIEW`, `USER_*`). |
| **Workflows** | `Workflows`, `WorkflowVersions` (`DRAFT`, `PUBLISHED`, `ARCHIVED`), `WorkflowSteps` (`ApproverType`: `USER`/`ROLE`/`MANAGER`, `ApprovalMode`: `ANY`/`ALL`, `DueHours`). Only `GET /api/v1/workflows/published` exists; `WorkflowsPage.jsx` is currently in static preview mode. |
| **Requests** | Create, list, view detail, and cancel (`PENDING` → `CANCELLED`). `uploads/attachments/` directory exists on disk without API wiring. |
| **Approvals** | List `pending` / `completed` tasks, `approve`, `reject`, and `returnRequest` with comments. |
| **Reports & Audit** | Approval resolution summary and paginated system audit trail (`ReportsPage.jsx`). |

---

## 2. v2 Implementation Roadmap

### Phase 1: Workflow Builder & Version Management (Backend + Frontend)
`WorkflowsPage.jsx` currently displays static preview data waiting for `/api/v1/workflows`.
- **Backend (`controllers/api/workflows.cfc`, `services/WorkflowService.cfc`)**:
  - `GET /api/v1/workflows` — List all workflows with latest/all versions (filtered by status/search).
  - `POST /api/v1/workflows` — Create workflow + initial `DRAFT` version (`WORKFLOW_CREATE`).
  - `GET /api/v1/workflows/:id` — Get workflow details, versions, and ordered steps.
  - `PUT /api/v1/workflows/:id` — Update workflow metadata or `DRAFT` version steps (`WORKFLOW_UPDATE`).
  - `POST /api/v1/workflows/:id/versions` — Clone a `PUBLISHED`/`ARCHIVED` version into a new `DRAFT` version.
  - `POST /api/v1/workflows/:id/versions/:versionId/publish` — Validate at least 1 step, archive prior `PUBLISHED` version, and publish the draft.
  - `POST /api/v1/workflows/:id/versions/:versionId/archive` — Archive an unused version.
- **Frontend (`WorkflowsPage.jsx`)**:
  - Replace hardcoded `WORKFLOWS` array with live `/api/v1/workflows` API calls.
  - Add a **Workflow Builder Modal/Drawer** to add/reorder/remove steps, select `ApproverType` (`USER`, `ROLE`, `MANAGER`), `ApprovalMode` (`ANY`, `ALL`), and `DueHours`.
  - Add **Publish** and **Clone New Version** actions with SweetAlert2 confirmation.

### Phase 2: Returned Request Edit & Resubmit Flow
Currently, approvers can mark a task `RETURNED`, which sets the request status to `RETURNED`, but requestors cannot edit and resubmit it.
- **Backend (`controllers/api/requests.cfc`, `services/RequestService.cfc`)**:
  - `PUT /api/v1/requests/:id` — Allow the original submitter to edit title/description/payload when status is `RETURNED`.
  - `POST /api/v1/requests/:id/resubmit` — Transition request back to `PENDING` and re-open/create approval tasks (either restarting from Step 1 or resuming from the returned step) with an audit log entry.
- **Frontend (`RequestsPage.jsx`)**:
  - Show **Edit & Resubmit** action on `RETURNED` requests, pre-filling `#request-form` with existing values and displaying the approver's return comments.

### Phase 3: File Attachments for Requests
`uploads/attachments/` is already present in the repository and `.gitignore`.
- **Database**: Add `dbo.RequestAttachments` (`AttachmentID`, `RequestID`, `OriginalFileName`, `StoredFileName`, `MimeType`, `FileSizeBytes`, `UploadedBy`, `UploadedAt`).
- **Backend (`controllers/api/attachments.cfc` or `requests.cfc`)**:
  - `POST /api/v1/requests/:id/attachments` — Multipart upload with allowlisted MIME types/extensions (`.pdf`, `.png`, `.jpg`, `.docx`, `.xlsx`) and max size enforcement.
  - `GET /api/v1/attachments/:id` — Authorized download (submitter, assigned approver, or admin).
  - `DELETE /api/v1/attachments/:id` — Allow removal while request is `PENDING` or `RETURNED`.
- **Frontend (`RequestsPage.jsx`, `ApprovalsPage.jsx`)**:
  - Multi-file upload input in `#request-form` and attachment preview/download links in request & approval detail modals.

### Phase 4: SLA Tracking, Overdue Alerts & Escalations
`WorkflowSteps.DueHours` is already stored in `dbo.WorkflowSteps`.
- **Database & Backend**:
  - Persist `DueAt` on `dbo.ApprovalTasks` when a task is created (`DATEADD(HOUR, DueHours, GETUTCDATE())`).
  - Expose `dueAt` and `isOverdue` in `approvals/pending` and `requests/:id` responses.
  - Add a scheduled task / endpoint (`POST /api/v1/approvals/escalate`) to notify or auto-escalate overdue tasks to the approver's manager or fallback admin role.
- **Frontend (`ApprovalsPage.jsx`, `DashboardPage.jsx`)**:
  - Display due date countdown / **Overdue** badge on pending tasks.
  - Add an **Overdue Tasks** KPI card on `DashboardPage.jsx`.

### Phase 5: Delegation / Out-of-Office & Bulk Approvals
- **Delegation (`dbo.UserDelegations`)**:
  - Allow users to configure an active delegate (`DelegateUserID`, `StartDate`, `EndDate`) or reassign a specific pending task (`POST /api/v1/approvals/:id/delegate`).
  - `WorkflowModel.resolveApproversForStep()` checks active delegations before creating `ApprovalTasks`.
- **Bulk Approvals (`ApprovalsPage.jsx`)**:
  - Row selection checkboxes in `DataTable` + `POST /api/v1/approvals/bulk-action` to approve/reject multiple selected pending tasks with a single comment.

### Phase 6: Conditional Step Routing & Dynamic Form Fields
- **Dynamic Request Fields**: Allow each workflow version to define a JSON field schema (e.g., `amount`, `department`, `leaveDays`) rendered dynamically in `#request-form`.
- **Rule Evaluation**: Evaluate step conditions (e.g., `amount > 5000` triggers Finance Director step; `amount <= 5000` auto-skips) inside `ApprovalService.cfc` when advancing steps.

### Phase 7: Notifications & Reporting Enhancements
- **In-App & Email Notifications**:
  - `dbo.Notifications` table + `GET /api/v1/notifications` + `PUT /api/v1/notifications/:id/read` + topbar bell badge in `Layout.jsx`.
  - Optional SMTP email dispatch on task assignment, return, rejection, and final approval.
- **Reports Export (`ReportsPage.jsx`)**:
  - Add **Export CSV** for Approval Resolution Summary and System Audit Trail (`GET /api/v1/reports/approvals/export`, `GET /api/v1/reports/audit/export`).
  - Add SLA compliance rate and average turnaround time charts.

---

## 3. Suggested Implementation Order

| Priority | Feature | Primary Value |
| :--- | :--- | :--- |
| **P0** | Workflow Builder & Versioning (`/api/v1/workflows`) | Unlocks admin self-service; removes hardcoded preview in `WorkflowsPage.jsx`. |
| **P0** | Returned Request Edit & Resubmit | Completes the `RETURNED` lifecycle already present in approvals. |
| **P1** | Request Attachments | Uses existing `uploads/attachments/` storage for real-world approval evidence. |
| **P1** | SLA Due Dates & Overdue Indicators | Activates existing `WorkflowSteps.DueHours` column. |
| **P2** | Delegation & Bulk Approvals | Prevents bottlenecks when approvers are out of office. |
| **P2** | In-App Notifications & CSV Export | Improves day-to-day usability and audit compliance. |
| **P3** | Conditional Routing & Dynamic Forms | Supports complex enterprise approval rules. |
