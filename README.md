# Workflow Approval Management System (REST API)

ColdFusion (CFML) + FW/1 + Microsoft SQL Server REST API implementing JWT authentication, RBAC authorization, versioned workflows, and audit logging.

## Prerequisites

- Adobe ColdFusion 2018 (or later)
- Microsoft SQL Server (2017+)
- CommandBox (`box install` for FW/1)

## Setup Instructions

1. **Install FW/1**:
   ```powershell
   box install
   ```
2. **Initialize SQL Server Database**:
   ```powershell
   cd database
   sqlcmd -S ".\MSSQL2019" -E -b -i install_all.sql
   ```
   This creates `WorkflowApprovalDB`, all tables and indexes, stored procedures, default roles/permissions, and the initial admin user:
   - Email: `admin@workflow.local`
   - Password: `Admin@123` (change immediately in production)

3. **Configure ColdFusion Datasource**:
   In ColdFusion Administrator, create a Microsoft SQL Server datasource named `WorkflowApprovalDB` pointing to `WorkflowApprovalDB`.

4. **Configure JWT Secret**:
   Set the `WORKFLOW_JWT_SECRET` environment variable (at least 32+ characters) before running in production.

5. **Test with Postman**:
   Import `postman/WorkflowApprovalAPI.postman_collection.json` and `postman/WorkflowApprovalAPI.postman_environment.json` into Postman.
