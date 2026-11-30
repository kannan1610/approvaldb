-- seeders/roles.sql
USE WorkflowApprovalDB;
GO

INSERT INTO dbo.Roles (RoleName, Description)
SELECT v.RoleName, v.Description
FROM (VALUES
    (N'Admin',    N'System administrator'),
    (N'Employee', N'Regular employee'),
    (N'Manager',  N'Department manager'),
    (N'HR',       N'Human resources'),
    (N'Finance',  N'Finance department')
) AS v(RoleName, Description)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Roles r WHERE r.RoleName = v.RoleName
);
GO
