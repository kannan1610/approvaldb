-- 002_create_users.sql
USE WorkflowApprovalDB;
GO

IF OBJECT_ID(N'dbo.Users', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Users (
        UserID INT IDENTITY(1,1) PRIMARY KEY,
        DepartmentID INT NULL,
        ManagerID INT NULL,
        FirstName NVARCHAR(100) NOT NULL,
        LastName NVARCHAR(100) NULL,
        Email NVARCHAR(255) NOT NULL UNIQUE,
        PasswordHash NVARCHAR(500) NOT NULL,
        EmployeeCode NVARCHAR(50) NULL UNIQUE,
        PhoneNumber NVARCHAR(20) NULL,
        Address NVARCHAR(500) NULL,
        Pincode NVARCHAR(20) NULL,
        IsActive BIT NOT NULL DEFAULT 1,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        UpdatedAt DATETIME2 NULL,
        CONSTRAINT FK_Users_Department FOREIGN KEY (DepartmentID) REFERENCES dbo.Departments(DepartmentID),
        CONSTRAINT FK_Users_Manager FOREIGN KEY (ManagerID) REFERENCES dbo.Users(UserID)
    );

    CREATE INDEX IX_Users_Email ON dbo.Users(Email);
    CREATE INDEX IX_Users_Department ON dbo.Users(DepartmentID);
END
GO

IF OBJECT_ID(N'dbo.RefreshTokens', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.RefreshTokens (
        RefreshTokenID BIGINT IDENTITY(1,1) PRIMARY KEY,
        UserID INT NOT NULL,
        TokenHash NVARCHAR(500) NOT NULL UNIQUE,
        ExpiresAt DATETIME2 NOT NULL,
        RevokedAt DATETIME2 NULL,
        CreatedAt DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_RefreshTokens_User FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
    );

    CREATE INDEX IX_RefreshTokens_User ON dbo.RefreshTokens(UserID, RevokedAt, ExpiresAt);
END
GO
