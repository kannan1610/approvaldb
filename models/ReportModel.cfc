component accessors="true" output="false" {

    property name="datasource";

    public array function getApprovalSummary() {
        var q = queryExecute(
            "SELECT r.RequestStatus,
                    COUNT(1) AS RequestCount,
                    AVG(CAST(DATEDIFF(MINUTE, r.SubmittedAt, ISNULL(r.CompletedAt, SYSUTCDATETIME())) AS FLOAT) / 60.0) AS AvgResolutionHours
             FROM dbo.ApprovalRequests r
             GROUP BY r.RequestStatus
             ORDER BY r.RequestStatus",
            {},
            { datasource : variables.datasource }
        );

        var rows = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( rows, {
                "requestStatus" : q.RequestStatus[ i ],
                "requestCount" : val( q.RequestCount[ i ] ),
                "avgResolutionHours" : numberFormat( val( q.AvgResolutionHours[ i ] ), "0.0" )
            } );
        }
        return rows;
    }

}
