component accessors="true" output="false" {

    property name="datasource";

    public struct function listRequests(
        numeric page = 1,
        numeric limit = 10,
        numeric submittedByUserId = 0,
        boolean canViewAll = false,
        string status = "",
        string search = ""
    ) {
        var whereClauses = [ "1=1" ];
        var params = {
            offset : { value : ( arguments.page - 1 ) * arguments.limit, cfsqltype : "cf_sql_integer" },
            limit  : { value : arguments.limit, cfsqltype : "cf_sql_integer" }
        };

        if ( !arguments.canViewAll ) {
            arrayAppend( whereClauses, "r.SubmittedBy = :submittedByUserId" );
            params[ "submittedByUserId" ] = { value : arguments.submittedByUserId, cfsqltype : "cf_sql_integer" };
        }

        if ( len( trim( arguments.status ) ) ) {
            arrayAppend( whereClauses, "r.RequestStatus = :status" );
            params[ "status" ] = { value : uCase( trim( arguments.status ) ), cfsqltype : "cf_sql_nvarchar" };
        }

        if ( len( trim( arguments.search ) ) ) {
            arrayAppend( whereClauses, "(r.RequestNumber LIKE :search OR r.RequestTitle LIKE :search OR w.WorkflowName LIKE :search)" );
            params[ "search" ] = { value : "%" & trim( arguments.search ) & "%", cfsqltype : "cf_sql_nvarchar" };
        }

        var whereSql = arrayToList( whereClauses, " AND " );

        var sql = "
            SELECT r.RequestID, r.RequestNumber, r.WorkflowVersionID, r.SubmittedBy,
                   r.RequestTitle, r.RequestDescription, r.RequestData,
                   r.RequestStatus, r.CurrentStepOrder, r.SubmittedAt, r.CompletedAt,
                   w.WorkflowName, w.WorkflowCode, wv.VersionNumber,
                   CONCAT(u.FirstName, N' ', ISNULL(u.LastName, N'')) AS SubmittedByName,
                   ws.StepName AS CurrentStepName,
                   (SELECT COUNT(1) FROM dbo.WorkflowSteps wsAll WHERE wsAll.WorkflowVersionID = r.WorkflowVersionID) AS TotalSteps,
                   COUNT(1) OVER() AS TotalRecords
            FROM dbo.ApprovalRequests r
            INNER JOIN dbo.WorkflowVersions wv ON wv.WorkflowVersionID = r.WorkflowVersionID
            INNER JOIN dbo.Workflows w ON w.WorkflowID = wv.WorkflowID
            INNER JOIN dbo.Users u ON u.UserID = r.SubmittedBy
            LEFT JOIN dbo.WorkflowSteps ws ON ws.WorkflowVersionID = r.WorkflowVersionID AND ws.StepOrder = r.CurrentStepOrder
            WHERE #whereSql#
            ORDER BY r.SubmittedAt DESC, r.RequestID DESC
            OFFSET :offset ROWS FETCH NEXT :limit ROWS ONLY
        ";

        var q = queryExecute( sql, params, { datasource : variables.datasource } );
        var rows = [];
        var totalRecords = q.recordCount > 0 ? val( q.TotalRecords[ 1 ] ) : 0;

        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( rows, mapRequestRow( q, i ) );
        }

        return {
            "rows" : rows,
            "totalRecords" : totalRecords
        };
    }

    public struct function findById( required numeric requestId ) {
        var q = queryExecute(
            "SELECT r.RequestID, r.RequestNumber, r.WorkflowVersionID, r.SubmittedBy,
                    r.RequestTitle, r.RequestDescription, r.RequestData,
                    r.RequestStatus, r.CurrentStepOrder, r.SubmittedAt, r.CompletedAt,
                    w.WorkflowName, w.WorkflowCode, wv.VersionNumber,
                    CONCAT(u.FirstName, N' ', ISNULL(u.LastName, N'')) AS SubmittedByName,
                    ws.StepName AS CurrentStepName,
                    (SELECT COUNT(1) FROM dbo.WorkflowSteps wsAll WHERE wsAll.WorkflowVersionID = r.WorkflowVersionID) AS TotalSteps
             FROM dbo.ApprovalRequests r
             INNER JOIN dbo.WorkflowVersions wv ON wv.WorkflowVersionID = r.WorkflowVersionID
             INNER JOIN dbo.Workflows w ON w.WorkflowID = wv.WorkflowID
             INNER JOIN dbo.Users u ON u.UserID = r.SubmittedBy
             LEFT JOIN dbo.WorkflowSteps ws ON ws.WorkflowVersionID = r.WorkflowVersionID AND ws.StepOrder = r.CurrentStepOrder
             WHERE r.RequestID = :requestId",
            { requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return mapRequestRow( q, 1 );
    }

    public numeric function createRequestWithTasks(
        required struct requestData,
        required struct firstStep,
        required array approverIds
    ) {
        var newRequestId = 0;

        transaction {
            var tempNumber = "REQ-TMP-" & createUUID();
            var qInsert = queryExecute(
                "INSERT INTO dbo.ApprovalRequests (
                    RequestNumber, WorkflowVersionID, SubmittedBy,
                    RequestTitle, RequestDescription, RequestData,
                    RequestStatus, CurrentStepOrder
                 )
                 OUTPUT INSERTED.RequestID
                 VALUES (
                    :requestNumber, :workflowVersionId, :submittedBy,
                    :requestTitle, :requestDescription, :requestData,
                    N'PENDING', :currentStepOrder
                 )",
                {
                    requestNumber : { value : tempNumber, cfsqltype : "cf_sql_nvarchar" },
                    workflowVersionId : { value : arguments.requestData.workflowVersionId, cfsqltype : "cf_sql_integer" },
                    submittedBy : { value : arguments.requestData.submittedBy, cfsqltype : "cf_sql_integer" },
                    requestTitle : { value : trim( arguments.requestData.requestTitle ), cfsqltype : "cf_sql_nvarchar" },
                    requestDescription : {
                        value : trim( arguments.requestData.requestDescription ?: "" ),
                        cfsqltype : "cf_sql_nvarchar",
                        null : !len( trim( arguments.requestData.requestDescription ?: "" ) )
                    },
                    requestData : { value : arguments.requestData.requestDataJson, cfsqltype : "cf_sql_nvarchar" },
                    currentStepOrder : { value : arguments.firstStep.stepOrder, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );

            newRequestId = val( qInsert.RequestID[ 1 ] );
            var formattedNumber = "REQ-" & ( 1000 + newRequestId );

            queryExecute(
                "UPDATE dbo.ApprovalRequests
                 SET RequestNumber = :requestNumber
                 WHERE RequestID = :requestId",
                {
                    requestNumber : { value : formattedNumber, cfsqltype : "cf_sql_nvarchar" },
                    requestId : { value : newRequestId, cfsqltype : "cf_sql_bigint" }
                },
                { datasource : variables.datasource }
            );

            for ( var approverId in arguments.approverIds ) {
                queryExecute(
                    "INSERT INTO dbo.ApprovalTasks (
                        RequestID, WorkflowStepID, AssignedTo, TaskStatus, DueAt
                     )
                     VALUES (
                        :requestId, :workflowStepId, :assignedTo, N'PENDING',
                        CASE WHEN :dueHours > 0 THEN DATEADD(HOUR, :dueHours, SYSUTCDATETIME()) ELSE NULL END
                     )",
                    {
                        requestId : { value : newRequestId, cfsqltype : "cf_sql_bigint" },
                        workflowStepId : { value : arguments.firstStep.workflowStepId, cfsqltype : "cf_sql_integer" },
                        assignedTo : { value : val( approverId ), cfsqltype : "cf_sql_integer" },
                        dueHours : { value : arguments.firstStep.dueHours, cfsqltype : "cf_sql_integer" }
                    },
                    { datasource : variables.datasource }
                );

                queryExecute(
                    "INSERT INTO dbo.Notifications (UserID, RequestID, Title, Message)
                     VALUES (:userId, :requestId, :title, :message)",
                    {
                        userId : { value : val( approverId ), cfsqltype : "cf_sql_integer" },
                        requestId : { value : newRequestId, cfsqltype : "cf_sql_bigint" },
                        title : { value : "New Approval Task: " & formattedNumber, cfsqltype : "cf_sql_nvarchar" },
                        message : { value : "You have a pending approval for: " & trim( arguments.requestData.requestTitle ), cfsqltype : "cf_sql_nvarchar" }
                    },
                    { datasource : variables.datasource }
                );
            }
        }

        return newRequestId;
    }

    public void function cancelRequest( required numeric requestId ) {
        transaction {
            queryExecute(
                "UPDATE dbo.ApprovalRequests
                 SET RequestStatus = N'CANCELLED',
                     UpdatedAt = SYSUTCDATETIME()
                 WHERE RequestID = :requestId",
                { requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" } },
                { datasource : variables.datasource }
            );

            queryExecute(
                "UPDATE dbo.ApprovalTasks
                 SET TaskStatus = N'CANCELLED'
                 WHERE RequestID = :requestId AND TaskStatus = N'PENDING'",
                { requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" } },
                { datasource : variables.datasource }
            );
        }
    }

    public void function updateReturnedRequest(
        required numeric requestId,
        required string requestTitle,
        string requestDescription = "",
        string requestDataJson = "{}"
    ) {
        queryExecute(
            "UPDATE dbo.ApprovalRequests
             SET RequestTitle = :requestTitle,
                 RequestDescription = :requestDescription,
                 RequestData = :requestData,
                 UpdatedAt = SYSUTCDATETIME()
             WHERE RequestID = :requestId",
            {
                requestTitle : { value : trim( arguments.requestTitle ), cfsqltype : "cf_sql_nvarchar" },
                requestDescription : {
                    value : trim( arguments.requestDescription ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.requestDescription ) )
                },
                requestData : { value : arguments.requestDataJson, cfsqltype : "cf_sql_nvarchar" },
                requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" }
            },
            { datasource : variables.datasource }
        );
    }

    public void function resubmitRequest(
        required numeric requestId,
        required string requestNumber,
        required string requestTitle,
        required struct firstStep,
        required array approverIds
    ) {
        transaction {
            queryExecute(
                "UPDATE dbo.ApprovalRequests
                 SET RequestStatus = N'PENDING',
                     CurrentStepOrder = :currentStepOrder,
                     CompletedAt = NULL,
                     UpdatedAt = SYSUTCDATETIME()
                 WHERE RequestID = :requestId",
                {
                    currentStepOrder : { value : arguments.firstStep.stepOrder, cfsqltype : "cf_sql_integer" },
                    requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" }
                },
                { datasource : variables.datasource }
            );

            for ( var approverId in arguments.approverIds ) {
                queryExecute(
                    "INSERT INTO dbo.ApprovalTasks (
                        RequestID, WorkflowStepID, AssignedTo, TaskStatus, DueAt
                     )
                     VALUES (
                        :requestId, :workflowStepId, :assignedTo, N'PENDING',
                        CASE WHEN :dueHours > 0 THEN DATEADD(HOUR, :dueHours, SYSUTCDATETIME()) ELSE NULL END
                     )",
                    {
                        requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" },
                        workflowStepId : { value : arguments.firstStep.workflowStepId, cfsqltype : "cf_sql_integer" },
                        assignedTo : { value : val( approverId ), cfsqltype : "cf_sql_integer" },
                        dueHours : { value : arguments.firstStep.dueHours, cfsqltype : "cf_sql_integer" }
                    },
                    { datasource : variables.datasource }
                );

                queryExecute(
                    "INSERT INTO dbo.Notifications (UserID, RequestID, Title, Message)
                     VALUES (:userId, :requestId, :title, :message)",
                    {
                        userId : { value : val( approverId ), cfsqltype : "cf_sql_integer" },
                        requestId : { value : arguments.requestId, cfsqltype : "cf_sql_bigint" },
                        title : { value : "Resubmitted Approval Task: " & arguments.requestNumber, cfsqltype : "cf_sql_nvarchar" },
                        message : { value : "Resubmitted request pending your approval: " & trim( arguments.requestTitle ), cfsqltype : "cf_sql_nvarchar" }
                    },
                    { datasource : variables.datasource }
                );
            }
        }
    }

    private struct function mapRequestRow( required query q, required numeric row ) {
        var parsedData = {};
        try {
            parsedData = deserializeJSON( arguments.q.RequestData[ arguments.row ] );
        } catch ( any e ) {
            parsedData = {};
        }

        return {
            "requestId" : int( val( arguments.q.RequestID[ arguments.row ] ) ),
            "requestNumber" : arguments.q.RequestNumber[ arguments.row ],
            "workflowVersionId" : int( val( arguments.q.WorkflowVersionID[ arguments.row ] ) ),
            "workflowName" : arguments.q.WorkflowName[ arguments.row ],
            "workflowCode" : arguments.q.WorkflowCode[ arguments.row ],
            "versionNumber" : int( val( arguments.q.VersionNumber[ arguments.row ] ) ),
            "submittedBy" : int( val( arguments.q.SubmittedBy[ arguments.row ] ) ),
            "submittedByName" : trim( arguments.q.SubmittedByName[ arguments.row ] ),
            "requestTitle" : arguments.q.RequestTitle[ arguments.row ],
            "requestDescription" : arguments.q.RequestDescription[ arguments.row ],
            "requestData" : parsedData,
            "requestStatus" : arguments.q.RequestStatus[ arguments.row ],
            "currentStepOrder" : isNumeric( arguments.q.CurrentStepOrder[ arguments.row ] ) ? int( val( arguments.q.CurrentStepOrder[ arguments.row ] ) ) : javacast( "null", "" ),
            "currentStepName" : arguments.q.CurrentStepName[ arguments.row ],
            "totalSteps" : int( val( arguments.q.TotalSteps[ arguments.row ] ) ),
            "submittedAt" : dateTimeFormat( arguments.q.SubmittedAt[ arguments.row ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ),
            "completedAt" : isDate( arguments.q.CompletedAt[ arguments.row ] ) ? dateTimeFormat( arguments.q.CompletedAt[ arguments.row ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" )
        };
    }

}
