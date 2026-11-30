-- 006_create_requests.sql
USE WorkflowApprovalDB;
GO

IF OBJECT_ID(N'dbo.ApprovalRequests', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ApprovalRequests (
        RequestID BIGINT IDENTITY(1,1) PRIMARY KEY,
        RequestNumber NVARCHAR(50) NOT NULL UNIQUE,
        WorkflowVersionID INT NOT NULL,
        SubmittedBy INT NOT NULL,
        RequestTitle NVARCHAR(250) NOT NULL,
        RequestDescription NVARCHAR(MAX) NULL,
        RequestData NVARCHAR(MAX) NOT NULL,
        RequestStatus NVARCHAR(30) NOT NULL DEFAULT 'PENDING',
        CurrentStepOrder INT NULL,
        SubmittedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CompletedAt DATETIME2 NULL,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        UpdatedAt DATETIME2 NULL,
        CONSTRAINT FK_Requests_WorkflowVersion FOREIGN KEY (WorkflowVersionID) REFERENCES dbo.WorkflowVersions(WorkflowVersionID),
        CONSTRAINT FK_Requests_User FOREIGN KEY (SubmittedBy) REFERENCES dbo.Users(UserID),
        CONSTRAINT CK_Requests_JSON CHECK (ISJSON(RequestData) = 1),
        CONSTRAINT CK_Requests_Status CHECK (
            RequestStatus IN ('PENDING', 'APPROVED', 'REJECTED', 'RETURNED', 'CANCELLED')
        )
    );

    CREATE INDEX IX_Requests_SubmittedBy ON dbo.ApprovalRequests(SubmittedBy, CreatedAt DESC);
    CREATE INDEX IX_Requests_Status ON dbo.ApprovalRequests(RequestStatus, SubmittedAt DESC);
END
GO

IF OBJECT_ID(N'dbo.Attachments', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Attachments (
        AttachmentID BIGINT IDENTITY(1,1) PRIMARY KEY,
        RequestID BIGINT NOT NULL,
        UploadedBy INT NOT NULL,
        OriginalFileName NVARCHAR(255) NOT NULL,
        StoredFileName NVARCHAR(255) NOT NULL,
        FilePath NVARCHAR(1000) NOT NULL,
        ContentType NVARCHAR(150) NULL,
        FileSize BIGINT NULL,
        UploadedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_Attachments_Request FOREIGN KEY (RequestID) REFERENCES dbo.ApprovalRequests(RequestID),
        CONSTRAINT FK_Attachments_User FOREIGN KEY (UploadedBy) REFERENCES dbo.Users(UserID)
    );
END
GO
