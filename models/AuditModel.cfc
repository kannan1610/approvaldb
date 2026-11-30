component accessors="true" output="false" {

    property name="datasource";

    public void function createAuditLog(
        numeric userId = 0,
        required string entityName,
        required string entityId,
        required string action,
        string oldValues = "",
        string newValues = "",
        string ipAddress = ""
    ) {
        queryExecute(
            "INSERT INTO dbo.AuditLogs (
                UserID, EntityName, EntityID, Action, OldValues, NewValues, IPAddress
             )
             VALUES (
                :userId, :entityName, :entityId, :action, :oldValues, :newValues, :ipAddress
             )",
            {
                userId : {
                    value : arguments.userId,
                    cfsqltype : "cf_sql_integer",
                    null : arguments.userId <= 0
                },
                entityName : { value : arguments.entityName, cfsqltype : "cf_sql_nvarchar" },
                entityId : { value : arguments.entityId, cfsqltype : "cf_sql_nvarchar" },
                action : { value : arguments.action, cfsqltype : "cf_sql_nvarchar" },
                oldValues : {
                    value : arguments.oldValues,
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( arguments.oldValues )
                },
                newValues : {
                    value : arguments.newValues,
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( arguments.newValues )
                },
                ipAddress : {
                    value : arguments.ipAddress,
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( arguments.ipAddress )
                }
            },
            { datasource : variables.datasource }
        );
    }

    public struct function listAuditLogs(
        numeric page = 1,
        numeric limit = 15,
        string entityName = "",
        string action = ""
    ) {
        var whereClauses = [ "1=1" ];
        var params = {
            offset : { value : ( arguments.page - 1 ) * arguments.limit, cfsqltype : "cf_sql_integer" },
            limit  : { value : arguments.limit, cfsqltype : "cf_sql_integer" }
        };

        if ( len( trim( arguments.entityName ) ) ) {
            arrayAppend( whereClauses, "a.EntityName = :entityName" );
            params[ "entityName" ] = { value : trim( arguments.entityName ), cfsqltype : "cf_sql_nvarchar" };
        }

        if ( len( trim( arguments.action ) ) ) {
            arrayAppend( whereClauses, "a.Action = :action" );
            params[ "action" ] = { value : uCase( trim( arguments.action ) ), cfsqltype : "cf_sql_nvarchar" };
        }

        var whereSql = arrayToList( whereClauses, " AND " );

        var q = queryExecute(
            "SELECT a.AuditLogID, a.UserID, a.EntityName, a.EntityID, a.Action,
                    a.OldValues, a.NewValues, a.IPAddress, a.CreatedAt,
                    CONCAT(u.FirstName, N' ', ISNULL(u.LastName, N'')) AS UserName,
                    u.Email AS UserEmail,
                    COUNT(1) OVER() AS TotalRecords
             FROM dbo.AuditLogs a
             LEFT JOIN dbo.Users u ON u.UserID = a.UserID
             WHERE #whereSql#
             ORDER BY a.CreatedAt DESC, a.AuditLogID DESC
             OFFSET :offset ROWS FETCH NEXT :limit ROWS ONLY",
            params,
            { datasource : variables.datasource }
        );

        var rows = [];
        var totalRecords = q.recordCount > 0 ? val( q.TotalRecords[ 1 ] ) : 0;

        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( rows, {
                "auditLogId" : val( q.AuditLogID[ i ] ),
                "userId" : isNumeric( q.UserID[ i ] ) ? val( q.UserID[ i ] ) : javacast( "null", "" ),
                "userName" : len( trim( q.UserName[ i ] ) ) ? trim( q.UserName[ i ] ) : "System",
                "userEmail" : q.UserEmail[ i ],
                "entityName" : q.EntityName[ i ],
                "entityId" : q.EntityID[ i ],
                "action" : q.Action[ i ],
                "oldValues" : q.OldValues[ i ],
                "newValues" : q.NewValues[ i ],
                "ipAddress" : q.IPAddress[ i ],
                "createdAt" : dateTimeFormat( q.CreatedAt[ i ], "yyyy-mm-dd'T'HH:nn:ss'Z'" )
            } );
        }

        return {
            "rows" : rows,
            "totalRecords" : totalRecords
        };
    }

}
