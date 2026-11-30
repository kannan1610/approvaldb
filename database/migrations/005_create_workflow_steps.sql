-- 005_create_workflow_steps.sql
USE WorkflowApprovalDB;
GO

IF OBJECT_ID(N'dbo.WorkflowSteps', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.WorkflowSteps (
        WorkflowStepID INT IDENTITY(1,1) PRIMARY KEY,
        WorkflowVersionID INT NOT NULL,
        StepName NVARCHAR(150) NOT NULL,
        StepOrder INT NOT NULL,
        ApproverType NVARCHAR(20) NOT NULL,
        ApproverUserID INT NULL,
        ApproverRoleID INT NULL,
        ApprovalMode NVARCHAR(10) NOT NULL DEFAULT 'ANY',
        DueHours INT NULL,
        IsMandatory BIT NOT NULL DEFAULT 1,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_WorkflowSteps_Version FOREIGN KEY (WorkflowVersionID) REFERENCES dbo.WorkflowVersions(WorkflowVersionID),
        CONSTRAINT FK_WorkflowSteps_User FOREIGN KEY (ApproverUserID) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_WorkflowSteps_Role FOREIGN KEY (ApproverRoleID) REFERENCES dbo.Roles(RoleID),
        CONSTRAINT UQ_WorkflowSteps_Order UNIQUE (WorkflowVersionID, StepOrder),
        CONSTRAINT CK_WorkflowSteps_ApproverType CHECK (ApproverType IN ('USER', 'ROLE', 'MANAGER')),
        CONSTRAINT CK_WorkflowSteps_ApprovalMode CHECK (ApprovalMode IN ('ANY', 'ALL')),
        CONSTRAINT CK_WorkflowSteps_Approver CHECK (
            (ApproverType = 'USER' AND ApproverUserID IS NOT NULL AND ApproverRoleID IS NULL) OR
            (ApproverType = 'ROLE' AND ApproverRoleID IS NOT NULL AND ApproverUserID IS NULL) OR
            (ApproverType = 'MANAGER' AND ApproverUserID IS NULL AND ApproverRoleID IS NULL)
        )
    );

    CREATE INDEX IX_WorkflowSteps_VersionOrder ON dbo.WorkflowSteps(WorkflowVersionID, StepOrder);
END
GO
