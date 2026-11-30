-- 007_create_approval_steps.sql
USE WorkflowApprovalDB;
GO

IF OBJECT_ID(N'dbo.ApprovalTasks', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ApprovalTasks (
        ApprovalTaskID BIGINT IDENTITY(1,1) PRIMARY KEY,
        RequestID BIGINT NOT NULL,
        WorkflowStepID INT NOT NULL,
        AssignedTo INT NOT NULL,
        TaskStatus NVARCHAR(20) NOT NULL DEFAULT 'PENDING',
        AssignedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        DueAt DATETIME2 NULL,
        ActionTakenBy INT NULL,
        ActionTakenAt DATETIME2 NULL,
        Comments NVARCHAR(2000) NULL,
        CONSTRAINT FK_ApprovalTasks_Request FOREIGN KEY (RequestID) REFERENCES dbo.ApprovalRequests(RequestID),
        CONSTRAINT FK_ApprovalTasks_Step FOREIGN KEY (WorkflowStepID) REFERENCES dbo.WorkflowSteps(WorkflowStepID),
        CONSTRAINT FK_ApprovalTasks_AssignedTo FOREIGN KEY (AssignedTo) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_ApprovalTasks_ActionUser FOREIGN KEY (ActionTakenBy) REFERENCES dbo.Users(UserID),
        CONSTRAINT CK_ApprovalTasks_Status CHECK (
            TaskStatus IN ('PENDING', 'APPROVED', 'REJECTED', 'RETURNED', 'CANCELLED')
        )
    );

    CREATE INDEX IX_ApprovalTasks_AssignedTo_Status ON dbo.ApprovalTasks(AssignedTo, TaskStatus, DueAt);
    CREATE INDEX IX_ApprovalTasks_Request ON dbo.ApprovalTasks(RequestID, WorkflowStepID);
END
GO

IF OBJECT_ID(N'dbo.ApprovalActions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ApprovalActions (
        ApprovalActionID BIGINT IDENTITY(1,1) PRIMARY KEY,
        RequestID BIGINT NOT NULL,
        ApprovalTaskID BIGINT NOT NULL,
        ActionBy INT NOT NULL,
        ActionType NVARCHAR(30) NOT NULL,
        Comments NVARCHAR(2000) NULL,
        ActionAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_ApprovalActions_Request FOREIGN KEY (RequestID) REFERENCES dbo.ApprovalRequests(RequestID),
        CONSTRAINT FK_ApprovalActions_Task FOREIGN KEY (ApprovalTaskID) REFERENCES dbo.ApprovalTasks(ApprovalTaskID),
        CONSTRAINT FK_ApprovalActions_User FOREIGN KEY (ActionBy) REFERENCES dbo.Users(UserID),
        CONSTRAINT CK_ApprovalActions_Type CHECK (
            ActionType IN ('APPROVED', 'REJECTED', 'RETURNED', 'COMMENTED', 'CANCELLED')
        )
    );

    CREATE INDEX IX_ApprovalActions_Request ON dbo.ApprovalActions(RequestID, ActionAt DESC);
END
GO
