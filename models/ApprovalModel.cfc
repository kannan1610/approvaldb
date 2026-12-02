component accessors="true" output="false" {

    property name="datasource";
    property name="workflowModel";

    public struct function listTasksForUser(
        required numeric userId,
        required string statusGroup,
        numeric page = 1,
        numeric limit = 10
    ) {
        var statusFilter = arguments.statusGroup == "COMPLETED"
            ? "t.TaskStatus IN (N'APPROVED', N'REJECTED', N'RETURNED')"
            : "t.TaskStatus = N'PENDING' AND r.RequestStatus = N'PENDING'";

        var q = queryExecute(
            "SELECT t.ApprovalTaskID, t.RequestID, t.WorkflowStepID, t.AssignedTo,
                    t.TaskStatus, t.AssignedAt, t.DueAt, t.ActionTakenAt, t.Comments,
                    r.RequestNumber, r.RequestTitle, r.RequestDescription, r.RequestStatus, r.SubmittedAt, r.SubmittedBy,
                    w.WorkflowName,
                    s.StepName, s.StepOrder, s.ApprovalMode,
                    CONCAT(u.FirstName, N' ', ISNULL(u.LastName, N'')) AS SubmittedByName,
                    CASE WHEN t.TaskStatus = N'PENDING' AND t.DueAt IS NOT NULL AND t.DueAt < SYSUTCDATETIME() THEN 1 ELSE 0 END AS IsOverdue,
                    COUNT(1) OVER() AS TotalRecords
             FROM dbo.ApprovalTasks t
             INNER JOIN dbo.ApprovalRequests r ON r.RequestID = t.RequestID
             INNER JOIN dbo.WorkflowVersions wv ON wv.WorkflowVersionID = r.WorkflowVersionID
             INNER JOIN dbo.Workflows w ON w.WorkflowID = wv.WorkflowID
             INNER JOIN dbo.WorkflowSteps s ON s.WorkflowStepID = t.WorkflowStepID
             INNER JOIN dbo.Users u ON u.UserID = r.SubmittedBy
             WHERE t.AssignedTo = :userId
               AND #statusFilter#
             ORDER BY t.AssignedAt DESC, t.ApprovalTaskID DESC
             OFFSET :offset ROWS FETCH NEXT :limit ROWS ONLY",
            {
                userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" },
                offset : { value : ( arguments.page - 1 ) * arguments.limit, cfsqltype : "cf_sql_integer" },
                limit  : { value : arguments.limit, cfsqltype : "cf_sql_integer" }
            },
            { datasource : variables.datasource }
        );

        var rows = [];
        var totalRecords = q.recordCount > 0 ? val( q.TotalRecords[ 1 ] ) : 0;

        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( rows, {
                "approvalTaskId" : int( val( q.ApprovalTaskID[ i ] ) ),
                "requestId" : int( val( q.RequestID[ i ] ) ),
                "requestNumber" : q.RequestNumber[ i ],
                "requestTitle" : q.RequestTitle[ i ],
                "requestDescription" : q.RequestDescription[ i ],
                "requestStatus" : q.RequestStatus[ i ],
                "workflowName" : q.WorkflowName[ i ],
                "workflowStepId" : int( val( q.WorkflowStepID[ i ] ) ),
                "stepName" : q.StepName[ i ],
                "stepOrder" : int( val( q.StepOrder[ i ] ) ),
                "approvalMode" : q.ApprovalMode[ i ],
                "taskStatus" : q.TaskStatus[ i ],
                "submittedBy" : int( val( q.SubmittedBy[ i ] ) ),
                "submittedByName" : trim( q.SubmittedByName[ i ] ),
                "assignedAt" : dateTimeFormat( q.AssignedAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ),
                "dueAt" : isDate( q.DueAt[ i ] ) ? dateTimeFormat( q.DueAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" ),
                "isOverdue" : ( val( q.IsOverdue[ i ] ) == 1 ),
                "actionTakenAt" : isDate( q.ActionTakenAt[ i ] ) ? dateTimeFormat( q.ActionTakenAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" ),
                "comments" : q.Comments[ i ]
            } );
        }

        return {
            "rows" : rows,
            "totalRecords" : totalRecords
        };
    }

    public struct function findTaskById( required numeric approvalTaskId ) {
        var q = queryExecute(
            "SELECT t.ApprovalTaskID, t.RequestID, t.WorkflowStepID, t.AssignedTo, t.TaskStatus,
                    r.WorkflowVersionID, r.RequestNumber, r.RequestTitle, r.RequestStatus, r.SubmittedBy,
                    s.StepOrder, s.ApprovalMode, s.StepName
             FROM dbo.ApprovalTasks t
             INNER JOIN dbo.ApprovalRequests r ON r.RequestID = t.RequestID
             INNER JOIN dbo.WorkflowSteps s ON s.WorkflowStepID = t.WorkflowStepID
             WHERE t.ApprovalTaskID = :approvalTaskId",
            { approvalTaskId : { value : arguments.approvalTaskId, cfsqltype : "cf_sql_bigint" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return {
            "approvalTaskId" : val( q.ApprovalTaskID[ 1 ] ),
            "requestId" : val( q.RequestID[ 1 ] ),
            "workflowStepId" : val( q.WorkflowStepID[ 1 ] ),
            "assignedTo" : val( q.AssignedTo[ 1 ] ),
            "taskStatus" : q.TaskStatus[ 1 ],
            "workflowVersionId" : val( q.WorkflowVersionID[ 1 ] ),
            "requestNumber" : q.RequestNumber[ 1 ],
            "requestTitle" : q.RequestTitle[ 1 ],
            "requestStatus" : q.RequestStatus[ 1 ],
            "submittedBy" : val( q.SubmittedBy[ 1 ] ),
            "stepOrder" : val( q.StepOrder[ 1 ] ),
            "approvalMode" : q.ApprovalMode[ 1 ],
            "stepName" : q.StepName[ 1 ]
        };
    }

    public struct function executeApprovalAction(
        required struct task,
        required string actionType,
        required numeric actorUserId,
        string comments = ""
    ) {
        var newRequestStatus = arguments.task.requestStatus;

        transaction {
            // Re-verify task is still PENDING inside transaction
            var qLock = queryExecute(
                "SELECT TaskStatus FROM dbo.ApprovalTasks WITH (UPDLOCK, ROWLOCK) WHERE ApprovalTaskID = :taskId",
                { taskId : { value : arguments.task.approvalTaskId, cfsqltype : "cf_sql_bigint" } },
                { datasource : variables.datasource }
            );

            if ( qLock.recordCount == 0 || qLock.TaskStatus[ 1 ] != "PENDING" ) {
                throw( type = "ConflictException", message = "Approval task is no longer pending" );
            }

            queryExecute(
                "UPDATE dbo.ApprovalTasks
                 SET TaskStatus = :taskStatus,
                     ActionTakenBy = :actorUserId,
                     ActionTakenAt = SYSUTCDATETIME(),
                     Comments = :comments
                 WHERE ApprovalTaskID = :taskId",
                {
                    taskStatus : { value : arguments.actionType, cfsqltype : "cf_sql_nvarchar" },
                    actorUserId : { value : arguments.actorUserId, cfsqltype : "cf_sql_integer" },
                    comments : {
                        value : trim( arguments.comments ),
                        cfsqltype : "cf_sql_nvarchar",
                        null : !len( trim( arguments.comments ) )
                    },
                    taskId : { value : arguments.task.approvalTaskId, cfsqltype : "cf_sql_bigint" }
                },
                { datasource : variables.datasource }
            );

            queryExecute(
                "INSERT INTO dbo.ApprovalActions (
                    RequestID, ApprovalTaskID, ActionBy, ActionType, Comments
                 )
                 VALUES (
                    :requestId, :taskId, :actorUserId, :actionType, :comments
                 )",
                {
                    requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" },
                    taskId : { value : arguments.task.approvalTaskId, cfsqltype : "cf_sql_bigint" },
                    actorUserId : { value : arguments.actorUserId, cfsqltype : "cf_sql_integer" },
                    actionType : { value : arguments.actionType, cfsqltype : "cf_sql_nvarchar" },
                    comments : {
                        value : trim( arguments.comments ),
                        cfsqltype : "cf_sql_nvarchar",
                        null : !len( trim( arguments.comments ) )
                    }
                },
                { datasource : variables.datasource }
            );

            if ( arguments.actionType == "REJECTED" || arguments.actionType == "RETURNED" ) {
                // Cancel any other pending tasks on this request
                queryExecute(
                    "UPDATE dbo.ApprovalTasks
                     SET TaskStatus = N'CANCELLED'
                     WHERE RequestID = :requestId AND TaskStatus = N'PENDING'",
                    { requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" } },
                    { datasource : variables.datasource }
                );

                newRequestStatus = arguments.actionType;
                queryExecute(
                    "UPDATE dbo.ApprovalRequests
                     SET RequestStatus = :requestStatus,
                         CompletedAt = CASE WHEN :requestStatus = N'REJECTED' THEN SYSUTCDATETIME() ELSE NULL END,
                         UpdatedAt = SYSUTCDATETIME()
                     WHERE RequestID = :requestId",
                    {
                        requestStatus : { value : newRequestStatus, cfsqltype : "cf_sql_nvarchar" },
                        requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" }
                    },
                    { datasource : variables.datasource }
                );

                createNotification(
                    userId = arguments.task.submittedBy,
                    requestId = arguments.task.requestId,
                    title = "Request " & arguments.task.requestNumber & " " & lCase( newRequestStatus ),
                    message = "Your request '" & arguments.task.requestTitle & "' was " & lCase( newRequestStatus ) & "."
                );
            } else if ( arguments.actionType == "APPROVED" ) {
                var stepComplete = true;

                if ( arguments.task.approvalMode == "ANY" ) {
                    queryExecute(
                        "UPDATE dbo.ApprovalTasks
                         SET TaskStatus = N'CANCELLED'
                         WHERE RequestID = :requestId
                           AND WorkflowStepID = :stepId
                           AND TaskStatus = N'PENDING'",
                        {
                            requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" },
                            stepId : { value : arguments.task.workflowStepId, cfsqltype : "cf_sql_integer" }
                        },
                        { datasource : variables.datasource }
                    );
                } else {
                    var qRem = queryExecute(
                        "SELECT COUNT(1) AS Remaining
                         FROM dbo.ApprovalTasks
                         WHERE RequestID = :requestId
                           AND WorkflowStepID = :stepId
                           AND TaskStatus = N'PENDING'",
                        {
                            requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" },
                            stepId : { value : arguments.task.workflowStepId, cfsqltype : "cf_sql_integer" }
                        },
                        { datasource : variables.datasource }
                    );
                    stepComplete = ( val( qRem.Remaining[ 1 ] ) == 0 );
                }

                if ( stepComplete ) {
                    var nextStep = variables.workflowModel.getStepByOrder(
                        workflowVersionId = arguments.task.workflowVersionId,
                        stepOrder = arguments.task.stepOrder + 1
                    );

                    if ( !structIsEmpty( nextStep ) ) {
                        var nextApprovers = variables.workflowModel.resolveApproversForStep(
                            step = nextStep,
                            submittedByUserId = arguments.task.submittedBy
                        );

                        if ( arrayIsEmpty( nextApprovers ) ) {
                            throw( type = "BusinessException", message = "No active approvers found for next step: " & nextStep.stepName );
                        }

                        queryExecute(
                            "UPDATE dbo.ApprovalRequests
                             SET CurrentStepOrder = :nextStepOrder,
                                 UpdatedAt = SYSUTCDATETIME()
                             WHERE RequestID = :requestId",
                            {
                                nextStepOrder : { value : nextStep.stepOrder, cfsqltype : "cf_sql_integer" },
                                requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" }
                            },
                            { datasource : variables.datasource }
                        );

                        for ( var approverId in nextApprovers ) {
                            queryExecute(
                                "INSERT INTO dbo.ApprovalTasks (
                                    RequestID, WorkflowStepID, AssignedTo, TaskStatus, DueAt
                                 )
                                 VALUES (
                                    :requestId, :workflowStepId, :assignedTo, N'PENDING',
                                    CASE WHEN :dueHours > 0 THEN DATEADD(HOUR, :dueHours, SYSUTCDATETIME()) ELSE NULL END
                                 )",
                                {
                                    requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" },
                                    workflowStepId : { value : nextStep.workflowStepId, cfsqltype : "cf_sql_integer" },
                                    assignedTo : { value : val( approverId ), cfsqltype : "cf_sql_integer" },
                                    dueHours : { value : nextStep.dueHours, cfsqltype : "cf_sql_integer" }
                                },
                                { datasource : variables.datasource }
                            );

                            createNotification(
                                userId = val( approverId ),
                                requestId = arguments.task.requestId,
                                title = "New Approval Task: " & arguments.task.requestNumber,
                                message = "Pending your approval (" & nextStep.stepName & "): " & arguments.task.requestTitle
                            );
                        }
                    } else {
                        newRequestStatus = "APPROVED";
                        queryExecute(
                            "UPDATE dbo.ApprovalRequests
                             SET RequestStatus = N'APPROVED',
                                 CompletedAt = SYSUTCDATETIME(),
                                 UpdatedAt = SYSUTCDATETIME()
                             WHERE RequestID = :requestId",
                            { requestId : { value : arguments.task.requestId, cfsqltype : "cf_sql_bigint" } },
                            { datasource : variables.datasource }
                        );

                        createNotification(
                            userId = arguments.task.submittedBy,
                            requestId = arguments.task.requestId,
                            title = "Request " & arguments.task.requestNumber & " approved",
                            message = "Your request '" & arguments.task.requestTitle & "' has been fully approved."
                        );
                    }
                }
            }
        }

        return {
            "approvalTaskId" : arguments.task.approvalTaskId,
            "requestId" : arguments.task.requestId,
            "requestNumber" : arguments.task.requestNumber,
            "taskStatus" : arguments.actionType,
            "requestStatus" : newRequestStatus
        };
    }

    private void function createNotification(
        required numeric userId,
        required numeric requestId,
        required string title,
        required string message
    ) {
        queryExecute(
            "INSERT INTO dbo.Notifications (UserID, RequestID, Title, Message)
             VALUES (:userId, :requestId, :title, :message)",
            {
                userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" },
                requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" },
                title : { value : arguments.title, cfsqltype : "cf_sql_nvarchar" },
                message : { value : arguments.message, cfsqltype : "cf_sql_nvarchar" }
            },
            { datasource : variables.datasource }
        );
    }

}
