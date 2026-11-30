-- 004_create_workflows.sql
USE WorkflowApprovalDB;
GO

IF OBJECT_ID(N'dbo.Workflows', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Workflows (
        WorkflowID INT IDENTITY(1,1) PRIMARY KEY,
        WorkflowName NVARCHAR(200) NOT NULL,
        WorkflowCode NVARCHAR(100) NOT NULL UNIQUE,
        Description NVARCHAR(1000) NULL,
        IsActive BIT NOT NULL DEFAULT 1,
        CreatedBy INT NOT NULL,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        UpdatedAt DATETIME2 NULL,
        CONSTRAINT FK_Workflows_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES dbo.Users(UserID)
    );
END
GO

IF OBJECT_ID(N'dbo.WorkflowVersions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.WorkflowVersions (
        WorkflowVersionID INT IDENTITY(1,1) PRIMARY KEY,
        WorkflowID INT NOT NULL,
        VersionNumber INT NOT NULL,
        VersionStatus NVARCHAR(20) NOT NULL DEFAULT 'DRAFT',
        PublishedAt DATETIME2 NULL,
        CreatedBy INT NOT NULL,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_WorkflowVersions_Workflow FOREIGN KEY (WorkflowID) REFERENCES dbo.Workflows(WorkflowID),
        CONSTRAINT FK_WorkflowVersions_CreatedBy FOREIGN KEY (CreatedBy) REFERENCES dbo.Users(UserID),
        CONSTRAINT UQ_WorkflowVersion UNIQUE(WorkflowID, VersionNumber),
        CONSTRAINT CK_WorkflowVersion_Status CHECK (VersionStatus IN ('DRAFT', 'PUBLISHED', 'ARCHIVED'))
    );

    CREATE INDEX IX_WorkflowVersions_Workflow ON dbo.WorkflowVersions(WorkflowID, VersionStatus);
END
GO
