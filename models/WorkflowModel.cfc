component accessors="true" output="false" {

    property name="datasource";

    public array function listPublishedWorkflows() {
        var q = queryExecute(
            "SELECT w.WorkflowID, w.WorkflowName, w.WorkflowCode, w.Description,
                    wv.WorkflowVersionID, wv.VersionNumber, wv.PublishedAt
             FROM dbo.Workflows w
             INNER JOIN dbo.WorkflowVersions wv ON wv.WorkflowID = w.WorkflowID
             WHERE w.IsActive = 1
               AND wv.VersionStatus = N'PUBLISHED'
             ORDER BY w.WorkflowName ASC",
            {},
            { datasource : variables.datasource }
        );

        var items = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( items, {
                "workflowId" : val( q.WorkflowID[ i ] ),
                "workflowName" : q.WorkflowName[ i ],
                "workflowCode" : q.WorkflowCode[ i ],
                "description" : q.Description[ i ],
                "workflowVersionId" : val( q.WorkflowVersionID[ i ] ),
                "versionNumber" : val( q.VersionNumber[ i ] )
            } );
        }
        return items;
    }

    public struct function getPublishedVersionById( required numeric workflowVersionId ) {
        var q = queryExecute(
            "SELECT w.WorkflowID, w.WorkflowName, w.WorkflowCode,
                    wv.WorkflowVersionID, wv.VersionNumber, wv.VersionStatus
             FROM dbo.WorkflowVersions wv
             INNER JOIN dbo.Workflows w ON w.WorkflowID = wv.WorkflowID
             WHERE wv.WorkflowVersionID = :workflowVersionId
               AND wv.VersionStatus = N'PUBLISHED'
               AND w.IsActive = 1",
            { workflowVersionId : { value : arguments.workflowVersionId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return {
            "workflowId" : val( q.WorkflowID[ 1 ] ),
            "workflowName" : q.WorkflowName[ 1 ],
            "workflowCode" : q.WorkflowCode[ 1 ],
            "workflowVersionId" : val( q.WorkflowVersionID[ 1 ] ),
            "versionNumber" : val( q.VersionNumber[ 1 ] )
        };
    }

    public struct function getFirstStep( required numeric workflowVersionId ) {
        return getStepByOrder( arguments.workflowVersionId, 0, true );
    }

    public struct function getStepByOrder(
        required numeric workflowVersionId,
        required numeric stepOrder,
        boolean firstAvailable = false
    ) {
        var sql = arguments.firstAvailable
            ? "SELECT TOP 1 WorkflowStepID, WorkflowVersionID, StepName, StepOrder,
                      ApproverType, ApproverUserID, ApproverRoleID, ApprovalMode, DueHours
               FROM dbo.WorkflowSteps
               WHERE WorkflowVersionID = :workflowVersionId
               ORDER BY StepOrder ASC"
            : "SELECT TOP 1 WorkflowStepID, WorkflowVersionID, StepName, StepOrder,
                      ApproverType, ApproverUserID, ApproverRoleID, ApprovalMode, DueHours
               FROM dbo.WorkflowSteps
               WHERE WorkflowVersionID = :workflowVersionId
                 AND StepOrder = :stepOrder";

        var params = {
            workflowVersionId : { value : arguments.workflowVersionId, cfsqltype : "cf_sql_integer" }
        };
        if ( !arguments.firstAvailable ) {
            params[ "stepOrder" ] = { value : arguments.stepOrder, cfsqltype : "cf_sql_integer" };
        }

        var q = queryExecute( sql, params, { datasource : variables.datasource } );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return {
            "workflowStepId" : val( q.WorkflowStepID[ 1 ] ),
            "workflowVersionId" : val( q.WorkflowVersionID[ 1 ] ),
            "stepName" : q.StepName[ 1 ],
            "stepOrder" : val( q.StepOrder[ 1 ] ),
            "approverType" : q.ApproverType[ 1 ],
            "approverUserId" : isNumeric( q.ApproverUserID[ 1 ] ) ? val( q.ApproverUserID[ 1 ] ) : 0,
            "approverRoleId" : isNumeric( q.ApproverRoleID[ 1 ] ) ? val( q.ApproverRoleID[ 1 ] ) : 0,
            "approvalMode" : q.ApprovalMode[ 1 ],
            "dueHours" : isNumeric( q.DueHours[ 1 ] ) ? val( q.DueHours[ 1 ] ) : 0
        };
    }

    public array function resolveApproversForStep(
        required struct step,
        required numeric submittedByUserId
    ) {
        var approverIds = [];

        if ( arguments.step.approverType == "USER" && arguments.step.approverUserId > 0 ) {
            arrayAppend( approverIds, arguments.step.approverUserId );
            return approverIds;
        }

        if ( arguments.step.approverType == "MANAGER" ) {
            var qMgr = queryExecute(
                "SELECT u.ManagerID
                 FROM dbo.Users u
                 INNER JOIN dbo.Users m ON m.UserID = u.ManagerID
                 WHERE u.UserID = :userId AND m.IsActive = 1",
                { userId : { value : arguments.submittedByUserId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            if ( qMgr.recordCount > 0 && isNumeric( qMgr.ManagerID[ 1 ] ) ) {
                arrayAppend( approverIds, val( qMgr.ManagerID[ 1 ] ) );
                return approverIds;
            }
            // Fallback to active Admin users when submitter has no reporting manager assigned
            return getActiveUserIdsByRoleName( "Admin" );
        }

        if ( arguments.step.approverType == "ROLE" && arguments.step.approverRoleId > 0 ) {
            var qRole = queryExecute(
                "SELECT ur.UserID
                 FROM dbo.UserRoles ur
                 INNER JOIN dbo.Users u ON u.UserID = ur.UserID
                 WHERE ur.RoleID = :roleId AND u.IsActive = 1",
                { roleId : { value : arguments.step.approverRoleId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            for ( var i = 1; i <= qRole.recordCount; i++ ) {
                arrayAppend( approverIds, int( val( qRole.UserID[ i ] ) ) );
            }
            if ( arrayIsEmpty( approverIds ) ) {
                return getActiveUserIdsByRoleName( "Admin" );
            }
        }

        return approverIds;
    }

    private array function getActiveUserIdsByRoleName( required string roleName ) {
        var q = queryExecute(
            "SELECT ur.UserID
             FROM dbo.UserRoles ur
             INNER JOIN dbo.Roles r ON r.RoleID = ur.RoleID
             INNER JOIN dbo.Users u ON u.UserID = ur.UserID
             WHERE r.RoleName = :roleName AND r.IsActive = 1 AND u.IsActive = 1",
            { roleName : { value : arguments.roleName, cfsqltype : "cf_sql_nvarchar" } },
            { datasource : variables.datasource }
        );
        var ids = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( ids, val( q.UserID[ i ] ) );
        }
        return ids;
    }

    public array function listAllWorkflows( string statusFilter = "" ) {
        var sql = "SELECT w.WorkflowID, w.WorkflowName, w.WorkflowCode, w.Description, w.IsActive,
                          wv.WorkflowVersionID, wv.VersionNumber, wv.VersionStatus, wv.PublishedAt, wv.CreatedAt
                   FROM dbo.Workflows w
                   INNER JOIN dbo.WorkflowVersions wv ON wv.WorkflowID = w.WorkflowID
                   WHERE w.IsActive = 1";
        var params = {};
        if ( len( trim( arguments.statusFilter ) ) ) {
            sql &= " AND wv.VersionStatus = :statusFilter";
            params[ "statusFilter" ] = { value : uCase( trim( arguments.statusFilter ) ), cfsqltype : "cf_sql_nvarchar" };
        }
        sql &= " ORDER BY w.WorkflowName ASC, wv.VersionNumber DESC";

        var q = queryExecute( sql, params, { datasource : variables.datasource } );
        var workflowsById = {};
        var orderedIds = [];

        for ( var i = 1; i <= q.recordCount; i++ ) {
            var wfId = int( val( q.WorkflowID[ i ] ) );
            if ( !structKeyExists( workflowsById, wfId ) ) {
                workflowsById[ wfId ] = {
                    "workflowId" : wfId,
                    "workflowName" : q.WorkflowName[ i ],
                    "workflowCode" : q.WorkflowCode[ i ],
                    "description" : q.Description[ i ],
                    "versions" : []
                };
                arrayAppend( orderedIds, wfId );
            }

            var verId = int( val( q.WorkflowVersionID[ i ] ) );
            arrayAppend( workflowsById[ wfId ].versions, {
                "workflowVersionId" : verId,
                "versionNumber" : int( val( q.VersionNumber[ i ] ) ),
                "versionStatus" : q.VersionStatus[ i ],
                "publishedAt" : isDate( q.PublishedAt[ i ] ) ? dateTimeFormat( q.PublishedAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" ),
                "createdAt" : isDate( q.CreatedAt[ i ] ) ? dateTimeFormat( q.CreatedAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" ),
                "steps" : getStepsForVersion( verId )
            } );
        }

        var result = [];
        for ( var id in orderedIds ) {
            var wf = workflowsById[ id ];
            wf[ "latestVersion" ] = arrayLen( wf.versions ) ? wf.versions[ 1 ] : {};
            arrayAppend( result, wf );
        }
        return result;
    }

    public struct function getWorkflowById( required numeric workflowId ) {
        var q = queryExecute(
            "SELECT WorkflowID, WorkflowName, WorkflowCode, Description, IsActive
             FROM dbo.Workflows
             WHERE WorkflowID = :workflowId AND IsActive = 1",
            { workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );
        if ( q.recordCount == 0 ) {
            return {};
        }

        var qVer = queryExecute(
            "SELECT WorkflowVersionID, VersionNumber, VersionStatus, PublishedAt, CreatedAt
             FROM dbo.WorkflowVersions
             WHERE WorkflowID = :workflowId
             ORDER BY VersionNumber DESC",
            { workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );

        var versions = [];
        for ( var i = 1; i <= qVer.recordCount; i++ ) {
            var verId = int( val( qVer.WorkflowVersionID[ i ] ) );
            arrayAppend( versions, {
                "workflowVersionId" : verId,
                "versionNumber" : int( val( qVer.VersionNumber[ i ] ) ),
                "versionStatus" : qVer.VersionStatus[ i ],
                "publishedAt" : isDate( qVer.PublishedAt[ i ] ) ? dateTimeFormat( qVer.PublishedAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" ),
                "createdAt" : isDate( qVer.CreatedAt[ i ] ) ? dateTimeFormat( qVer.CreatedAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" ),
                "steps" : getStepsForVersion( verId )
            } );
        }

        return {
            "workflowId" : int( val( q.WorkflowID[ 1 ] ) ),
            "workflowName" : q.WorkflowName[ 1 ],
            "workflowCode" : q.WorkflowCode[ 1 ],
            "description" : q.Description[ 1 ],
            "versions" : versions
        };
    }

    public array function getStepsForVersion( required numeric workflowVersionId ) {
        var q = queryExecute(
            "SELECT s.WorkflowStepID, s.WorkflowVersionID, s.StepName, s.StepOrder,
                    s.ApproverType, s.ApproverUserID, s.ApproverRoleID, s.ApprovalMode, s.DueHours,
                    r.RoleName AS ApproverRoleName,
                    CONCAT(u.FirstName, N' ', ISNULL(u.LastName, N'')) AS ApproverUserName
             FROM dbo.WorkflowSteps s
             LEFT JOIN dbo.Roles r ON r.RoleID = s.ApproverRoleID
             LEFT JOIN dbo.Users u ON u.UserID = s.ApproverUserID
             WHERE s.WorkflowVersionID = :workflowVersionId
             ORDER BY s.StepOrder ASC",
            { workflowVersionId : { value : arguments.workflowVersionId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );
        var steps = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( steps, {
                "workflowStepId" : int( val( q.WorkflowStepID[ i ] ) ),
                "stepName" : q.StepName[ i ],
                "stepOrder" : int( val( q.StepOrder[ i ] ) ),
                "approverType" : q.ApproverType[ i ],
                "approverUserId" : isNumeric( q.ApproverUserID[ i ] ) ? int( val( q.ApproverUserID[ i ] ) ) : javacast( "null", "" ),
                "approverRoleId" : isNumeric( q.ApproverRoleID[ i ] ) ? int( val( q.ApproverRoleID[ i ] ) ) : javacast( "null", "" ),
                "approverRoleName" : q.ApproverRoleName[ i ],
                "approverUserName" : trim( q.ApproverUserName[ i ] ),
                "approvalMode" : q.ApprovalMode[ i ],
                "dueHours" : isNumeric( q.DueHours[ i ] ) ? int( val( q.DueHours[ i ] ) ) : 0
            } );
        }
        return steps;
    }

    public boolean function workflowCodeExists( required string workflowCode ) {
        var q = queryExecute(
            "SELECT TOP 1 WorkflowID FROM dbo.Workflows WHERE WorkflowCode = :workflowCode",
            { workflowCode : { value : uCase( trim( arguments.workflowCode ) ), cfsqltype : "cf_sql_nvarchar" } },
            { datasource : variables.datasource }
        );
        return q.recordCount > 0;
    }

    public numeric function createWorkflow(
        required string workflowName,
        required string workflowCode,
        string description = "",
        required numeric createdBy,
        required array steps
    ) {
        var newWorkflowId = 0;
        transaction {
            var qWf = queryExecute(
                "INSERT INTO dbo.Workflows (WorkflowName, WorkflowCode, Description, IsActive, CreatedBy)
                 OUTPUT INSERTED.WorkflowID
                 VALUES (:workflowName, :workflowCode, :description, 1, :createdBy)",
                {
                    workflowName : { value : trim( arguments.workflowName ), cfsqltype : "cf_sql_nvarchar" },
                    workflowCode : { value : uCase( trim( arguments.workflowCode ) ), cfsqltype : "cf_sql_nvarchar" },
                    description : {
                        value : trim( arguments.description ),
                        cfsqltype : "cf_sql_nvarchar",
                        null : !len( trim( arguments.description ) )
                    },
                    createdBy : { value : arguments.createdBy, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );
            newWorkflowId = val( qWf.WorkflowID[ 1 ] );

            var qVer = queryExecute(
                "INSERT INTO dbo.WorkflowVersions (WorkflowID, VersionNumber, VersionStatus, CreatedBy)
                 OUTPUT INSERTED.WorkflowVersionID
                 VALUES (:workflowId, 1, N'DRAFT', :createdBy)",
                {
                    workflowId : { value : newWorkflowId, cfsqltype : "cf_sql_integer" },
                    createdBy : { value : arguments.createdBy, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );
            var newVersionId = val( qVer.WorkflowVersionID[ 1 ] );
            insertSteps( newVersionId, arguments.steps );
        }
        return newWorkflowId;
    }

    public void function updateDraftVersion(
        required numeric workflowId,
        required numeric versionId,
        required string workflowName,
        string description = "",
        required array steps
    ) {
        transaction {
            queryExecute(
                "UPDATE dbo.Workflows
                 SET WorkflowName = :workflowName,
                     Description = :description
                 WHERE WorkflowID = :workflowId",
                {
                    workflowName : { value : trim( arguments.workflowName ), cfsqltype : "cf_sql_nvarchar" },
                    description : {
                        value : trim( arguments.description ),
                        cfsqltype : "cf_sql_nvarchar",
                        null : !len( trim( arguments.description ) )
                    },
                    workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );

            queryExecute(
                "DELETE FROM dbo.WorkflowSteps WHERE WorkflowVersionID = :versionId",
                { versionId : { value : arguments.versionId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );

            insertSteps( arguments.versionId, arguments.steps );
        }
    }

    public struct function createDraftVersion(
        required numeric workflowId,
        required numeric createdBy
    ) {
        var newVersionId = 0;
        var nextVersionNumber = 1;
        transaction {
            var qLatest = queryExecute(
                "SELECT TOP 1 WorkflowVersionID, VersionNumber
                 FROM dbo.WorkflowVersions
                 WHERE WorkflowID = :workflowId
                 ORDER BY VersionNumber DESC",
                { workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            var sourceVersionId = qLatest.recordCount > 0 ? val( qLatest.WorkflowVersionID[ 1 ] ) : 0;
            nextVersionNumber = qLatest.recordCount > 0 ? val( qLatest.VersionNumber[ 1 ] ) + 1 : 1;

            var qNew = queryExecute(
                "INSERT INTO dbo.WorkflowVersions (WorkflowID, VersionNumber, VersionStatus, CreatedBy)
                 OUTPUT INSERTED.WorkflowVersionID
                 VALUES (:workflowId, :versionNumber, N'DRAFT', :createdBy)",
                {
                    workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" },
                    versionNumber : { value : nextVersionNumber, cfsqltype : "cf_sql_integer" },
                    createdBy : { value : arguments.createdBy, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );
            newVersionId = val( qNew.WorkflowVersionID[ 1 ] );

            if ( sourceVersionId > 0 ) {
                var sourceSteps = getStepsForVersion( sourceVersionId );
                if ( arrayLen( sourceSteps ) ) {
                    insertSteps( newVersionId, sourceSteps );
                }
            }
        }
        return {
            "workflowVersionId" : newVersionId,
            "versionNumber" : nextVersionNumber,
            "versionStatus" : "DRAFT"
        };
    }

    public void function publishVersion(
        required numeric workflowId,
        required numeric versionId
    ) {
        transaction {
            queryExecute(
                "UPDATE dbo.WorkflowVersions
                 SET VersionStatus = N'ARCHIVED'
                 WHERE WorkflowID = :workflowId
                   AND VersionStatus = N'PUBLISHED'
                   AND WorkflowVersionID <> :versionId",
                {
                    workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" },
                    versionId : { value : arguments.versionId, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );

            queryExecute(
                "UPDATE dbo.WorkflowVersions
                 SET VersionStatus = N'PUBLISHED',
                     PublishedAt = SYSUTCDATETIME()
                 WHERE WorkflowVersionID = :versionId
                   AND WorkflowID = :workflowId",
                {
                    versionId : { value : arguments.versionId, cfsqltype : "cf_sql_integer" },
                    workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" }
                },
                { datasource : variables.datasource }
            );
        }
    }

    public void function archiveVersion(
        required numeric workflowId,
        required numeric versionId
    ) {
        queryExecute(
            "UPDATE dbo.WorkflowVersions
             SET VersionStatus = N'ARCHIVED'
             WHERE WorkflowVersionID = :versionId
               AND WorkflowID = :workflowId",
            {
                versionId : { value : arguments.versionId, cfsqltype : "cf_sql_integer" },
                workflowId : { value : arguments.workflowId, cfsqltype : "cf_sql_integer" }
            },
            { datasource : variables.datasource }
        );
    }

    public array function listRoles() {
        var q = queryExecute(
            "SELECT RoleID, RoleName FROM dbo.Roles WHERE IsActive = 1 ORDER BY RoleName ASC",
            {},
            { datasource : variables.datasource }
        );
        var roles = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( roles, {
                "roleId" : int( val( q.RoleID[ i ] ) ),
                "roleName" : q.RoleName[ i ]
            } );
        }
        return roles;
    }

    private void function insertSteps(
        required numeric versionId,
        required array steps
    ) {
        var orderIdx = 1;
        for ( var s in arguments.steps ) {
            var approverType = uCase( trim( s.approverType ?: "MANAGER" ) );
            var approverUserId = ( approverType == "USER" && val( s.approverUserId ?: 0 ) > 0 ) ? val( s.approverUserId ) : 0;
            var approverRoleId = ( approverType == "ROLE" && val( s.approverRoleId ?: 0 ) > 0 ) ? val( s.approverRoleId ) : 0;
            var approvalMode = uCase( trim( s.approvalMode ?: "ANY" ) );
            var dueHours = val( s.dueHours ?: 24 );

            queryExecute(
                "INSERT INTO dbo.WorkflowSteps (
                    WorkflowVersionID, StepName, StepOrder, ApproverType,
                    ApproverUserID, ApproverRoleID, ApprovalMode, DueHours
                 )
                 VALUES (
                    :versionId, :stepName, :stepOrder, :approverType,
                    :approverUserId, :approverRoleId, :approvalMode, :dueHours
                 )",
                {
                    versionId : { value : arguments.versionId, cfsqltype : "cf_sql_integer" },
                    stepName : { value : trim( s.stepName ), cfsqltype : "cf_sql_nvarchar" },
                    stepOrder : { value : orderIdx, cfsqltype : "cf_sql_integer" },
                    approverType : { value : approverType, cfsqltype : "cf_sql_nvarchar" },
                    approverUserId : { value : approverUserId, cfsqltype : "cf_sql_integer", null : ( approverUserId <= 0 ) },
                    approverRoleId : { value : approverRoleId, cfsqltype : "cf_sql_integer", null : ( approverRoleId <= 0 ) },
                    approvalMode : { value : approvalMode, cfsqltype : "cf_sql_nvarchar" },
                    dueHours : { value : dueHours, cfsqltype : "cf_sql_integer", null : ( dueHours <= 0 ) }
                },
                { datasource : variables.datasource }
            );
            orderIdx++;
        }
    }

}
