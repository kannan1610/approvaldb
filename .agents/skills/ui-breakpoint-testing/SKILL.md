---
name: ui-breakpoint-testing
description: >-
  Breakpoint-level responsive Playwright testing across desktop, tablet, mobile,
  and small-mobile viewports, including UI element layout/overflow checks and
  testing integrated packages/plugins (SweetAlert2/swal, @tanstack/react-table
  DataTable, react-select MultiSelect, react-hot-toast, and Recharts).
---

# UI Breakpoint & Plugin Testing Guide (`FlowApprove`)

Use this skill when writing or reviewing Playwright E2E tests for responsive layouts, device breakpoints, UI element visibility/overflow, and third-party UI packages.

---

## 1. Device Breakpoints Matrix

Breakpoints below match the CSS `@media` rules in `frontend/src/styles/index.css` and the default viewport in `frontend/playwright.config.js`:

| Device Tier | Viewport (`width x height`) | CSS Media Rule | Expected Layout & UI Behavior |
| :--- | :--- | :--- | :--- |
| **Desktop** | `1366 x 800` | Default (`>= 1025px`) | `.sidebar` permanently visible; `.menu-toggle-btn` hidden; `.topbar-title` and `.topbar-roles` visible; `.stats-grid` 4 columns; `.charts-grid` 2 columns. |
| **Tablet** | `768 x 1024` | `@media (max-width: 1024px)` | `.sidebar` collapsed off-canvas (`translateX(-100%)`); `.menu-toggle-btn` visible; `.topbar-roles` hidden; `.stats-grid` 2 columns; `.charts-grid` 1 column. |
| **Mobile** | `390 x 844` | `@media (max-width: 767px)` | `.topbar-title`, `.user-meta`, and `.logout-btn span` hidden; `.topbar-brand-mobile` visible; `.page-header` stacked vertically; `.form-row` 1 column; `.toolbar-search` / `.toolbar-filter` full width; `.pagination` stacked. |
| **Small Mobile** | `320 x 568` | `@media (max-width: 480px)` | `.stats-grid` collapses to 1 column (`1fr`); all cards, modals, and Swal popups fit within `320px` width with zero horizontal page overflow. |

### Playwright Viewport Iteration Pattern

```ts
const VIEWPORTS = [
  { name: 'desktop', width: 1366, height: 800 },
  { name: 'tablet', width: 768, height: 1024 },
  { name: 'mobile', width: 390, height: 844 },
  { name: 'small-mobile', width: 320, height: 568 },
] as const;

for (const vp of VIEWPORTS) {
  test.describe(`Viewport: ${vp.name} (${vp.width}x${vp.height})`, () => {
    test.use({ viewport: { width: vp.width, height: vp.height } });
    // ...breakpoint-specific assertions
  });
}
```

---

## 2. Core UI Element & Layout Checks

Run these checks across every target route (`/login`, `/`, `/requests`, `/approvals`, `/workflows`, `/users`, `/reports`):

1. **No Horizontal Document Overflow**:
   ```ts
   const hasOverflow = await page.evaluate(
     () => document.documentElement.scrollWidth > window.innerWidth
   );
   expect(hasOverflow).toBe(false);
   ```
2. **Viewport Containment for Key Interactive Elements**:
   Verify primary action buttons, search inputs, and modals have a non-null `boundingBox()` with `x >= 0` and `x + width <= vp.width`.
3. **Responsive Navigation Drawer (`<= 1024px`)**:
   - Initially `.sidebar` does not have `.open` and `.sidebar-backdrop` is not visible.
   - Click `.menu-toggle-btn` -> `.sidebar.open` and `.sidebar-backdrop` become visible.
   - Click `.sidebar-close-btn` (or `.sidebar-backdrop`) -> `.sidebar` loses `.open`.
4. **Topbar Elements by Breakpoint**:
   - Desktop (`1366px`): `.topbar-title` and `.topbar-roles` visible; `.topbar-brand-mobile` and `.menu-toggle-btn` hidden.
   - Mobile (`<= 767px`): `.topbar-brand-mobile` and `.menu-toggle-btn` visible; `.topbar-title` and `.user-meta` hidden; `.logout-btn` remains clickable.
5. **Forms & Modals**:
   - On `<= 767px`, `.modal-backdrop` padding shrinks (`12px`) and `.form-row` stacks to a single column; verify submit/cancel buttons remain reachable without horizontal overflow.

---

## 3. Package & Plugin Testing Patterns

### A. SweetAlert2 (`sweetalert2` — `frontend/src/utils/swal.js`)
Used for confirmations (`confirmAction` in `RequestsPage.jsx`, `UsersPage.jsx`) and themed alerts (`showSwalSuccess`, `showSwalError`).

- **Selectors**:
  - Container & popup: `.swal2-container`, `.swal2-popup.swal-responsive-popup`
  - Content: `.swal2-title`, `.swal2-html-container`
  - Buttons: `.swal2-confirm`, `.swal2-cancel` (`reverseButtons: true`, `focusCancel: true`)
- **What to Verify**:
  1. Triggering the destructive action (e.g., Cancel Request / Deactivate User) opens `.swal2-popup.swal-responsive-popup`.
  2. Clicking `.swal2-cancel` dismisses the dialog without mutating data.
  3. Clicking `.swal2-confirm` completes the action and closes `.swal2-container`.
  4. On mobile/small-mobile (`390px`, `320px`), `.swal-responsive-popup` respects `max-width: calc(100vw - 32px)` and its bounding box fits inside the viewport.

### B. DataTable (`@tanstack/react-table` — `frontend/src/components/DataTable.jsx`)
Used across `DashboardPage.jsx`, `RequestsPage.jsx`, `ApprovalsPage.jsx`, `WorkflowsPage.jsx`, `UsersPage.jsx`, and `ReportsPage.jsx`.

- **Selectors**:
  - Wrapper & scroll container: `.datatable-container`, `.table-wrap`
  - Table & headers: `table.datatable`, `thead th`, `th.sortable-th`, `.sort-icon`
  - Empty / loading state: `td.table-state-cell`
  - Pagination: `.pagination`, `.pagination-actions`, `button:has-text("Previous")`, `button:has-text("Next")`
- **What to Verify**:
  1. **Sorting**: Click `th.sortable-th` and assert row order changes (ascending -> descending).
  2. **Pagination**: Verify `Showing page X of Y (N total)` text, `Previous` disabled on page 1, `Next` enabled when `totalPages > 1`, and clicking `Next` advances the page.
  3. **Empty State**: Apply a non-matching search/filter and assert `td.table-state-cell` displays the empty message.
  4. **Mobile Scroll Isolation**: On `390px` / `320px`, `.table-wrap` scrolls internally (`overflow-x: auto`) while `document.documentElement.scrollWidth <= window.innerWidth` remains `false` for page overflow, and `.pagination` stacks cleanly.

### C. MultiSelect (`react-select` — `frontend/src/components/MultiSelect.jsx`)
- **Selectors**:
  - Control / input: `[aria-label="<ariaLabel>"]` or container wrapping `.css-*-control` / `input[role="combobox"]`
  - Menu & options: `[role="listbox"]`, `[role="option"]`
  - Selected chips & clear: chip text + remove button `[aria-label^="Remove "]`
- **What to Verify**:
  1. Open the combobox, select multiple options, and confirm selected chips render.
  2. Remove a single chip and verify the remaining selection persists.
  3. On mobile (`390px`), verify the dropdown menu (`zIndex: 60`) renders above surrounding cards without clipping outside the viewport.

### D. Toast Notifications (`react-hot-toast` — `frontend/src/utils/toast.js`, `App.jsx`)
- **Selectors**: `[role="status"]` (live region rendered by `<Toaster />`) or exact toast message text via `page.getByText(...)`.
- **What to Verify**:
  1. Success/error actions (`notifySuccess`, `notifyError`, `notifyInfo`) render a visible toast within the viewport across all breakpoints.

### E. Charts (`recharts` — `DashboardPage.jsx`)
- **Selectors**: `.charts-grid`, `.chart-card`, `.chart-body`, `.recharts-responsive-container`, `svg.recharts-surface`
- **What to Verify**:
  1. `svg.recharts-surface` is visible with non-zero `width` and `height` on desktop, tablet, and mobile.
  2. `.charts-grid` renders 2 columns on desktop (`>= 1025px`) and stacks to 1 column on tablet/mobile (`<= 1024px`).

---

## 4. Guardrails

- Follow all conventions in `.agents/skills/project-repo/SKILL.md` (relative URLs, `/login` sign-in helper, `frontend/tests/generated/` output path).
- **Never edit application source files** when generating tests.
- Prefer `test.use({ viewport })` or `page.setViewportSize(...)` over resizing the OS browser window manually.
