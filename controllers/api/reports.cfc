component accessors="true" output="false" {

    property name="fw";
    property name="reportService";
    property name="authorizationMiddleware";
    property name="appConstants";

    public void function approvals( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REPORT_VIEW );
        var result = variables.reportService.getApprovalsReport();
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function audit( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REPORT_VIEW );
        var result = variables.reportService.getAuditLogs( arguments.rc );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

}
