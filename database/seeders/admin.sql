-- seeders/admin.sql
-- Seeds default Administration department and Admin user (admin@workflow.local / Admin@123)
-- IMPORTANT: Change the default password immediately in production.
USE WorkflowApprovalDB;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Departments WHERE DepartmentCode = N'ADMIN')
BEGIN
    INSERT INTO dbo.Departments (DepartmentName, DepartmentCode, Description)
    VALUES (N'Administration', N'ADMIN', N'System Administration and Governance');
END
GO

DECLARE @DeptID INT = (SELECT TOP 1 DepartmentID FROM dbo.Departments WHERE DepartmentCode = N'ADMIN');

IF NOT EXISTS (SELECT 1 FROM dbo.Users WHERE Email = N'admin@workflow.local')
BEGIN
    INSERT INTO dbo.Users (
        DepartmentID,
        ManagerID,
        FirstName,
        LastName,
        Email,
        PasswordHash,
        EmployeeCode,
        PhoneNumber,
        IsActive
    )
    VALUES (
        @DeptID,
        NULL,
        N'System',
        N'Administrator',
        N'admin@workflow.local',
        N'pbkdf2_sha256$100000$a1b2c3d4e5f60718293a4b5c6d7e8f90$jShI733MBTbuUZU0KtrkDGpJBFIYfr4D0y+3Q7fAMho=',
        N'EMP-0001',
        N'+1-000-000-0000',
        1
    );
END
GO

DECLARE @AdminUserID INT = (SELECT TOP 1 UserID FROM dbo.Users WHERE Email = N'admin@workflow.local');
DECLARE @AdminRoleID INT = (SELECT TOP 1 RoleID FROM dbo.Roles WHERE RoleName = N'Admin');

IF @AdminUserID IS NOT NULL AND @AdminRoleID IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM dbo.UserRoles WHERE UserID = @AdminUserID AND RoleID = @AdminRoleID)
BEGIN
    INSERT INTO dbo.UserRoles (UserID, RoleID)
    VALUES (@AdminUserID, @AdminRoleID);
END
GO
