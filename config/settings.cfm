<cfscript>
// Application Environment & Security Settings
// IMPORTANT: Override jwtSecret via environment variable WORKFLOW_JWT_SECRET in production.
variables.appSettings = {
    "environment" : "development",
    "appName" : "WorkflowApprovalAPI",
    "jwtSecret" : createObject( "java", "java.lang.System" ).getenv( "WORKFLOW_JWT_SECRET" ) ?: "CHANGE_ME_DEV_ONLY_64_CHAR_SECRET_KEY_WORKFLOW_APPROVAL_2026_CF",
    "jwtIssuer" : "WorkflowApprovalAPI",
    "cors" : {
        "allowedOrigins" : [
            "http://localhost:5173",
            "http://127.0.0.1:5173",
            "http://localhost:3000",
            "http://127.0.0.1:3000",
            "http://localhost:8500",
            "http://127.0.0.1:8500"
        ],
        "allowedMethods" : "GET, POST, PUT, PATCH, DELETE, OPTIONS",
        "allowedHeaders" : "Content-Type, Authorization, X-Requested-With, Accept",
        "maxAge" : "86400"
    },
    "rateLimit" : {
        "loginMaxAttempts" : 10,
        "loginWindowSeconds" : 300
    },
    "uploads" : {
        "directory" : expandPath( "./uploads/attachments" ),
        "maxFileSizeBytes" : 10485760, // 10 MB
        "allowedExtensions" : [ "pdf", "doc", "docx", "xls", "xlsx", "png", "jpg", "jpeg" ]
    }
};
</cfscript>
