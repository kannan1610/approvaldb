component accessors="true" output="false" {

    property name="fw";
    property name="approvalService";
    property name="authorizationMiddleware";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public void function pending( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.APPROVAL_ACTION );
        var result = variables.approvalService.listPending(
            rc = arguments.rc,
            auth = request.auth
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function completed( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.APPROVAL_ACTION );
        var result = variables.approvalService.listCompleted(
            rc = arguments.rc,
            auth = request.auth
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function approve( required struct rc ) {
        handleDecision( arguments.rc, "APPROVED" );
    }

    public void function reject( required struct rc ) {
        handleDecision( arguments.rc, "REJECTED" );
    }

    public void function returnRequest( required struct rc ) {
        handleDecision( arguments.rc, "RETURNED" );
    }

    public void function bulkAction( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.APPROVAL_ACTION );
        var body = variables.validationHelper.getJsonBody();
        var result = variables.approvalService.bulkAction(
            body = body,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    private void function handleDecision(
        required struct rc,
        required string actionType
    ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.APPROVAL_ACTION );
        var taskId = val( arguments.rc.id ?: 0 );
        if ( taskId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid approval task ID" ),
                400
            );
            return;
        }

        var body = variables.validationHelper.getJsonBody();
        var result = variables.approvalService.takeAction(
            approvalTaskId = taskId,
            actionType = arguments.actionType,
            body = body,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

}
