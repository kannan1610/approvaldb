component accessors="true" output="false" {

    property name="fw";
    property name="requestService";
    property name="authorizationMiddleware";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public void function publishedWorkflows( required struct rc ) {
        var result = variables.requestService.listPublishedWorkflows();
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function index( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REQUEST_VIEW );
        var result = variables.requestService.listRequests(
            rc = arguments.rc,
            auth = request.auth
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function show( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REQUEST_VIEW );
        var requestId = val( arguments.rc.id ?: 0 );
        if ( requestId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid request ID" ),
                400
            );
            return;
        }

        var result = variables.requestService.getRequest(
            requestId = requestId,
            auth = request.auth
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function create( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REQUEST_CREATE );
        var body = variables.validationHelper.getJsonBody();
        var result = variables.requestService.createRequest(
            body = body,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function cancel( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REQUEST_CANCEL );
        var requestId = val( arguments.rc.id ?: 0 );
        if ( requestId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid request ID" ),
                400
            );
            return;
        }

        var result = variables.requestService.cancelRequest(
            requestId = requestId,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function update( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REQUEST_CREATE );
        var requestId = val( arguments.rc.id ?: 0 );
        if ( requestId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid request ID" ), 400 );
            return;
        }
        var body = variables.validationHelper.getJsonBody();
        var result = variables.requestService.updateRequest(
            requestId = requestId,
            body = body,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function resubmit( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.REQUEST_CREATE );
        var requestId = val( arguments.rc.id ?: 0 );
        if ( requestId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid request ID" ), 400 );
            return;
        }
        var result = variables.requestService.resubmitRequest(
            requestId = requestId,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

}
