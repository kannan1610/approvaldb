-- seeders/workflows.sql
-- Seeds default published workflows, versions, and approval steps.
USE WorkflowApprovalDB;
GO

DECLARE @AdminUserID INT = (SELECT TOP 1 UserID FROM dbo.Users ORDER BY UserID ASC);
DECLARE @ManagerRoleID INT = (SELECT TOP 1 RoleID FROM dbo.Roles WHERE RoleName = N'Manager');
DECLARE @HRRoleID INT = (SELECT TOP 1 RoleID FROM dbo.Roles WHERE RoleName = N'HR');
DECLARE @FinanceRoleID INT = (SELECT TOP 1 RoleID FROM dbo.Roles WHERE RoleName = N'Finance');
DECLARE @AdminRoleID INT = (SELECT TOP 1 RoleID FROM dbo.Roles WHERE RoleName = N'Admin');

IF @AdminUserID IS NOT NULL
BEGIN
    -- 1. Employee Leave Request
    IF NOT EXISTS (SELECT 1 FROM dbo.Workflows WHERE WorkflowCode = N'LEAVE_REQ')
    BEGIN
        INSERT INTO dbo.Workflows (WorkflowName, WorkflowCode, Description, IsActive, CreatedBy)
        VALUES (N'Employee Leave Request', N'LEAVE_REQ', N'Leave approval workflow (Manager -> HR)', 1, @AdminUserID);
    END

    DECLARE @LeaveWfID INT = (SELECT WorkflowID FROM dbo.Workflows WHERE WorkflowCode = N'LEAVE_REQ');
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowVersions WHERE WorkflowID = @LeaveWfID AND VersionNumber = 1)
    BEGIN
        INSERT INTO dbo.WorkflowVersions (WorkflowID, VersionNumber, VersionStatus, PublishedAt, CreatedBy)
        VALUES (@LeaveWfID, 1, N'PUBLISHED', SYSUTCDATETIME(), @AdminUserID);
    END

    DECLARE @LeaveVerID INT = (SELECT TOP 1 WorkflowVersionID FROM dbo.WorkflowVersions WHERE WorkflowID = @LeaveWfID AND VersionNumber = 1);
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowSteps WHERE WorkflowVersionID = @LeaveVerID)
    BEGIN
        INSERT INTO dbo.WorkflowSteps (WorkflowVersionID, StepName, StepOrder, ApproverType, ApproverRoleID, ApprovalMode, DueHours)
        VALUES
            (@LeaveVerID, N'Manager Approval', 1, N'MANAGER', NULL, N'ANY', 24),
            (@LeaveVerID, N'HR Approval', 2, N'ROLE', @HRRoleID, N'ANY', 48);
    END

    -- 2. Purchase Request
    IF NOT EXISTS (SELECT 1 FROM dbo.Workflows WHERE WorkflowCode = N'PURCHASE_REQ')
    BEGIN
        INSERT INTO dbo.Workflows (WorkflowName, WorkflowCode, Description, IsActive, CreatedBy)
        VALUES (N'Purchase Request', N'PURCHASE_REQ', N'Procurement workflow (Manager -> Finance -> Admin)', 1, @AdminUserID);
    END

    DECLARE @PurchaseWfID INT = (SELECT WorkflowID FROM dbo.Workflows WHERE WorkflowCode = N'PURCHASE_REQ');
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowVersions WHERE WorkflowID = @PurchaseWfID AND VersionNumber = 1)
    BEGIN
        INSERT INTO dbo.WorkflowVersions (WorkflowID, VersionNumber, VersionStatus, PublishedAt, CreatedBy)
        VALUES (@PurchaseWfID, 1, N'PUBLISHED', SYSUTCDATETIME(), @AdminUserID);
    END

    DECLARE @PurchaseVerID INT = (SELECT TOP 1 WorkflowVersionID FROM dbo.WorkflowVersions WHERE WorkflowID = @PurchaseWfID AND VersionNumber = 1);
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowSteps WHERE WorkflowVersionID = @PurchaseVerID)
    BEGIN
        INSERT INTO dbo.WorkflowSteps (WorkflowVersionID, StepName, StepOrder, ApproverType, ApproverRoleID, ApprovalMode, DueHours)
        VALUES
            (@PurchaseVerID, N'Manager Approval', 1, N'MANAGER', NULL, N'ANY', 24),
            (@PurchaseVerID, N'Finance Approval', 2, N'ROLE', @FinanceRoleID, N'ANY', 48),
            (@PurchaseVerID, N'Director Approval', 3, N'ROLE', @AdminRoleID, N'ANY', 72);
    END

    -- 3. Expense Reimbursement
    IF NOT EXISTS (SELECT 1 FROM dbo.Workflows WHERE WorkflowCode = N'EXPENSE_REQ')
    BEGIN
        INSERT INTO dbo.Workflows (WorkflowName, WorkflowCode, Description, IsActive, CreatedBy)
        VALUES (N'Expense Reimbursement', N'EXPENSE_REQ', N'Expense claim workflow (Manager -> Finance)', 1, @AdminUserID);
    END

    DECLARE @ExpenseWfID INT = (SELECT WorkflowID FROM dbo.Workflows WHERE WorkflowCode = N'EXPENSE_REQ');
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowVersions WHERE WorkflowID = @ExpenseWfID AND VersionNumber = 1)
    BEGIN
        INSERT INTO dbo.WorkflowVersions (WorkflowID, VersionNumber, VersionStatus, PublishedAt, CreatedBy)
        VALUES (@ExpenseWfID, 1, N'PUBLISHED', SYSUTCDATETIME(), @AdminUserID);
    END

    DECLARE @ExpenseVerID INT = (SELECT TOP 1 WorkflowVersionID FROM dbo.WorkflowVersions WHERE WorkflowID = @ExpenseWfID AND VersionNumber = 1);
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowSteps WHERE WorkflowVersionID = @ExpenseVerID)
    BEGIN
        INSERT INTO dbo.WorkflowSteps (WorkflowVersionID, StepName, StepOrder, ApproverType, ApproverRoleID, ApprovalMode, DueHours)
        VALUES
            (@ExpenseVerID, N'Manager Approval', 1, N'MANAGER', NULL, N'ANY', 24),
            (@ExpenseVerID, N'Finance Verification', 2, N'ROLE', @FinanceRoleID, N'ANY', 48);
    END

    -- 4. IT Access Request
    IF NOT EXISTS (SELECT 1 FROM dbo.Workflows WHERE WorkflowCode = N'IT_ACCESS')
    BEGIN
        INSERT INTO dbo.Workflows (WorkflowName, WorkflowCode, Description, IsActive, CreatedBy)
        VALUES (N'IT Access Request', N'IT_ACCESS', N'System & infrastructure access approval', 1, @AdminUserID);
    END

    DECLARE @ItWfID INT = (SELECT WorkflowID FROM dbo.Workflows WHERE WorkflowCode = N'IT_ACCESS');
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowVersions WHERE WorkflowID = @ItWfID AND VersionNumber = 1)
    BEGIN
        INSERT INTO dbo.WorkflowVersions (WorkflowID, VersionNumber, VersionStatus, PublishedAt, CreatedBy)
        VALUES (@ItWfID, 1, N'PUBLISHED', SYSUTCDATETIME(), @AdminUserID);
    END

    DECLARE @ItVerID INT = (SELECT TOP 1 WorkflowVersionID FROM dbo.WorkflowVersions WHERE WorkflowID = @ItWfID AND VersionNumber = 1);
    IF NOT EXISTS (SELECT 1 FROM dbo.WorkflowSteps WHERE WorkflowVersionID = @ItVerID)
    BEGIN
        INSERT INTO dbo.WorkflowSteps (WorkflowVersionID, StepName, StepOrder, ApproverType, ApproverRoleID, ApprovalMode, DueHours)
        VALUES
            (@ItVerID, N'Manager Approval', 1, N'MANAGER', NULL, N'ANY', 24),
            (@ItVerID, N'IT Admin Approval', 2, N'ROLE', @AdminRoleID, N'ANY', 24);
    END
END
GO
