-- 010_add_user_address_pincode.sql
USE WorkflowApprovalDB;
GO

IF COL_LENGTH(N'dbo.Users', N'Address') IS NULL
BEGIN
    ALTER TABLE dbo.Users ADD Address NVARCHAR(500) NULL;
END
GO

IF COL_LENGTH(N'dbo.Users', N'Pincode') IS NULL
BEGIN
    ALTER TABLE dbo.Users ADD Pincode NVARCHAR(20) NULL;
END
GO
