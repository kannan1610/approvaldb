-- Master SQL installation script (run with sqlcmd -i database/install_all.sql)
:r migrations/000_create_database.sql
:r migrations/001_create_departments.sql
:r migrations/002_create_users.sql
:r migrations/003_create_roles_and_permissions.sql
:r migrations/004_create_workflows.sql
:r migrations/005_create_workflow_steps.sql
:r migrations/006_create_requests.sql
:r migrations/007_create_approval_steps.sql
:r migrations/008_create_notifications.sql
:r migrations/009_create_audit_logs.sql
:r migrations/010_add_user_address_pincode.sql
:r seeders/roles.sql
:r seeders/permissions.sql
:r seeders/admin.sql
:r seeders/workflows.sql
:r stored-procedures/usp_GetPendingApprovals.sql
:r stored-procedures/usp_GetApprovalReport.sql
