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

}
