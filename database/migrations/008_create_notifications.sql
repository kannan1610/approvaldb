-- 008_create_notifications.sql
USE WorkflowApprovalDB;
GO

IF OBJECT_ID(N'dbo.Notifications', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Notifications (
        NotificationID BIGINT IDENTITY(1,1) PRIMARY KEY,
        UserID INT NOT NULL,
        RequestID BIGINT NULL,
        Title NVARCHAR(200) NOT NULL,
        Message NVARCHAR(1000) NOT NULL,
        IsRead BIT NOT NULL DEFAULT 0,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        ReadAt DATETIME2 NULL,
        CONSTRAINT FK_Notifications_User FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_Notifications_Request FOREIGN KEY (RequestID) REFERENCES dbo.ApprovalRequests(RequestID)
    );

    CREATE INDEX IX_Notifications_User_Read ON dbo.Notifications(UserID, IsRead, CreatedAt DESC);
END
GO
