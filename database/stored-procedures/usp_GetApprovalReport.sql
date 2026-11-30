-- stored-procedures/usp_GetApprovalReport.sql
USE WorkflowApprovalDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetApprovalReport
    @StartDate DATETIME2 = NULL,
    @EndDate DATETIME2 = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        r.RequestStatus,
        COUNT(1) AS RequestCount,
        AVG(DATEDIFF(HOUR, r.SubmittedAt, ISNULL(r.CompletedAt, SYSUTCDATETIME()))) AS AvgResolutionHours
    FROM dbo.ApprovalRequests r
    WHERE (@StartDate IS NULL OR r.SubmittedAt >= @StartDate)
      AND (@EndDate IS NULL OR r.SubmittedAt <= @EndDate)
    GROUP BY r.RequestStatus
    ORDER BY r.RequestStatus;
END
GO
