-- seeders/permissions.sql
USE WorkflowApprovalDB;
GO

INSERT INTO dbo.Permissions (PermissionName, Description)
SELECT v.PermissionName, v.Description
FROM (VALUES
    (N'USER_CREATE',     N'Create users'),
    (N'USER_VIEW',       N'View users'),
    (N'USER_UPDATE',     N'Update users'),
    (N'WORKFLOW_CREATE', N'Create workflows'),
    (N'WORKFLOW_UPDATE', N'Update workflows'),
    (N'REQUEST_CREATE',  N'Submit requests'),
    (N'REQUEST_VIEW',    N'View requests'),
    (N'REQUEST_CANCEL',  N'Cancel requests'),
    (N'APPROVAL_ACTION', N'Approve or reject requests'),
    (N'REPORT_VIEW',     N'View reports')
) AS v(PermissionName, Description)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Permissions p WHERE p.PermissionName = v.PermissionName
);
GO

-- Assign all permissions to Admin role
INSERT INTO dbo.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
CROSS JOIN dbo.Permissions p
WHERE r.RoleName = N'Admin'
  AND NOT EXISTS (
      SELECT 1 FROM dbo.RolePermissions rp
      WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID
  );
GO

-- Assign standard permissions to Employee
INSERT INTO dbo.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
INNER JOIN dbo.Permissions p ON p.PermissionName IN (N'REQUEST_CREATE', N'REQUEST_VIEW', N'REQUEST_CANCEL')
WHERE r.RoleName = N'Employee'
  AND NOT EXISTS (
      SELECT 1 FROM dbo.RolePermissions rp
      WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID
  );
GO

-- Assign Manager, HR, Finance permissions
INSERT INTO dbo.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM dbo.Roles r
INNER JOIN dbo.Permissions p ON p.PermissionName IN (
    N'USER_VIEW', N'REQUEST_CREATE', N'REQUEST_VIEW', N'REQUEST_CANCEL', N'APPROVAL_ACTION', N'REPORT_VIEW'
)
WHERE r.RoleName IN (N'Manager', N'HR', N'Finance')
  AND NOT EXISTS (
      SELECT 1 FROM dbo.RolePermissions rp
      WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID
  );
GO
