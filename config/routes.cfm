<cfscript>
// FW/1 REST API Routes (/api/v1/...)
// Note: Specific static routes are placed before parameterized {id} routes.
variables.apiRoutes = [
    // Health check
    { "$GET/api/v1/health" : "/auth/health" },

    // Authentication APIs
    { "$POST/api/v1/auth/login" : "/auth/login" },
    { "$POST/api/v1/auth/refresh" : "/auth/refresh" },
    { "$POST/api/v1/auth/logout" : "/auth/logout" },
    { "$GET/api/v1/auth/me" : "/auth/me" },

    // User Management APIs (specific/parameterized routes before collection root)
    { "$GET/api/v1/users/inactive" : "/users/inactive" },
    { "$DELETE/api/v1/users/:id/permanent" : "/users/hardDelete/id/:id" },
    { "$PUT/api/v1/users/:id/roles" : "/users/assignRoles/id/:id" },
    { "$GET/api/v1/users/:id" : "/users/show/id/:id" },
    { "$PUT/api/v1/users/:id" : "/users/update/id/:id" },
    { "$DELETE/api/v1/users/:id" : "/users/deactivate/id/:id" },
    { "$GET/api/v1/users" : "/users/index" },
    { "$POST/api/v1/users" : "/users/create" },

    // Workflow & Request Management APIs
    { "$GET/api/v1/workflows/published" : "/requests/publishedWorkflows" },
    { "$GET/api/v1/workflows/roles" : "/workflows/roles" },
    { "$POST/api/v1/workflows/:id/versions/:versionId/publish" : "/workflows/publish/id/:id/versionId/:versionId" },
    { "$POST/api/v1/workflows/:id/versions/:versionId/archive" : "/workflows/archive/id/:id/versionId/:versionId" },
    { "$POST/api/v1/workflows/:id/versions" : "/workflows/createVersion/id/:id" },
    { "$GET/api/v1/workflows/:id" : "/workflows/show/id/:id" },
    { "$PUT/api/v1/workflows/:id" : "/workflows/update/id/:id" },
    { "$GET/api/v1/workflows" : "/workflows/index" },
    { "$POST/api/v1/workflows" : "/workflows/create" },
    { "$POST/api/v1/requests/:id/cancel" : "/requests/cancel/id/:id" },
    { "$POST/api/v1/requests/:id/resubmit" : "/requests/resubmit/id/:id" },
    { "$PUT/api/v1/requests/:id" : "/requests/update/id/:id" },
    { "$GET/api/v1/requests/:id" : "/requests/show/id/:id" },
    { "$GET/api/v1/requests" : "/requests/index" },
    { "$POST/api/v1/requests" : "/requests/create" },

    // Approval Management APIs
    { "$GET/api/v1/approvals/pending" : "/approvals/pending" },
    { "$GET/api/v1/approvals/completed" : "/approvals/completed" },
    { "$POST/api/v1/approvals/bulk-action" : "/approvals/bulkAction" },
    { "$POST/api/v1/approvals/:id/approve" : "/approvals/approve/id/:id" },
    { "$POST/api/v1/approvals/:id/reject" : "/approvals/reject/id/:id" },
    { "$POST/api/v1/approvals/:id/return" : "/approvals/returnRequest/id/:id" },

    // Reports & Audit APIs
    { "$GET/api/v1/reports/approvals" : "/reports/approvals" },
    { "$GET/api/v1/reports/audit" : "/reports/audit" },

    // CORS Preflight fallback for /api/v1/*
    { "$OPTIONS/api/v1/*" : "/auth/preflight" }
];
</cfscript>
