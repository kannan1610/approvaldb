<cfscript>
// Application-wide constants
variables.appConstants = {
    "API_VERSION" : "v1",
    "DEFAULT_PAGE" : 1,
    "DEFAULT_LIMIT" : 10,
    "MAX_LIMIT" : 100,
    "JWT_ALGORITHM" : "HS256",
    "JWT_ACCESS_TTL_SECONDS" : 900,       // 15 minutes
    "JWT_REFRESH_TTL_SECONDS" : 604800,   // 7 days
    "PASSWORD_ITERATIONS" : 100000,
    "PASSWORD_KEY_LENGTH" : 256,
    "ROLES" : {
        "ADMIN" : "Admin",
        "EMPLOYEE" : "Employee",
        "MANAGER" : "Manager",
        "HR" : "HR",
        "FINANCE" : "Finance"
    },
    "PERMISSIONS" : {
        "USER_CREATE" : "USER_CREATE",
        "USER_VIEW" : "USER_VIEW",
        "USER_UPDATE" : "USER_UPDATE",
        "WORKFLOW_CREATE" : "WORKFLOW_CREATE",
        "WORKFLOW_UPDATE" : "WORKFLOW_UPDATE",
        "REQUEST_CREATE" : "REQUEST_CREATE",
        "REQUEST_VIEW" : "REQUEST_VIEW",
        "REQUEST_CANCEL" : "REQUEST_CANCEL",
        "APPROVAL_ACTION" : "APPROVAL_ACTION",
        "REPORT_VIEW" : "REPORT_VIEW"
    },
    "REQUEST_STATUS" : {
        "PENDING" : "PENDING",
        "APPROVED" : "APPROVED",
        "REJECTED" : "REJECTED",
        "RETURNED" : "RETURNED",
        "CANCELLED" : "CANCELLED"
    },
    "TASK_STATUS" : {
        "PENDING" : "PENDING",
        "APPROVED" : "APPROVED",
        "REJECTED" : "REJECTED",
        "RETURNED" : "RETURNED",
        "CANCELLED" : "CANCELLED"
    },
    "WORKFLOW_VERSION_STATUS" : {
        "DRAFT" : "DRAFT",
        "PUBLISHED" : "PUBLISHED",
        "ARCHIVED" : "ARCHIVED"
    },
    "APPROVAL_MODE" : {
        "ANY" : "ANY",
        "ALL" : "ALL"
    },
    "APPROVER_TYPE" : {
        "USER" : "USER",
        "ROLE" : "ROLE",
        "MANAGER" : "MANAGER"
    }
};
</cfscript>
