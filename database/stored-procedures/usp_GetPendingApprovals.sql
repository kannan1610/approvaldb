-- stored-procedures/usp_GetPendingApprovals.sql
USE WorkflowApprovalDB;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetPendingApprovals
    @UserID INT,
    @Page INT = 1,
    @Limit INT = 10
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Offset INT = (@Page - 1) * @Limit;

    SELECT
        t.ApprovalTaskID,
        t.RequestID,
        r.RequestNumber,
        r.RequestTitle,
        r.RequestStatus,
        r.SubmittedAt,
        s.WorkflowStepID,
        s.StepName,
        s.StepOrder,
        s.ApprovalMode,
        t.TaskStatus,
        t.AssignedAt,
        t.DueAt,
        u.UserID AS SubmittedByUserID,
        CONCAT(u.FirstName, N' ', ISNULL(u.LastName, N'')) AS SubmittedByName,
        u.Email AS SubmittedByEmail,
        COUNT(1) OVER() AS TotalRecords
    FROM dbo.ApprovalTasks t
    INNER JOIN dbo.ApprovalRequests r ON r.RequestID = t.RequestID
    INNER JOIN dbo.WorkflowSteps s ON s.WorkflowStepID = t.WorkflowStepID
    INNER JOIN dbo.Users u ON u.UserID = r.SubmittedBy
    WHERE t.AssignedTo = @UserID
      AND t.TaskStatus = N'PENDING'
      AND r.RequestStatus = N'PENDING'
    ORDER BY ISNULL(t.DueAt, DATEADD(YEAR, 10, t.AssignedAt)) ASC, t.AssignedAt ASC
    OFFSET @Offset ROWS FETCH NEXT @Limit ROWS ONLY;
END
GO
