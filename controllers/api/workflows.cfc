component accessors="true" output="false" {

    property name="fw";
    property name="workflowService";
    property name="authorizationMiddleware";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public void function index( required struct rc ) {
        var result = variables.workflowService.listWorkflows( arguments.rc );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function roles( required struct rc ) {
        var result = variables.workflowService.listRoles();
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function show( required struct rc ) {
        var workflowId = val( arguments.rc.id ?: 0 );
        if ( workflowId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid workflow ID" ), 400 );
            return;
        }
        var result = variables.workflowService.getWorkflow( workflowId );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function create( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.WORKFLOW_CREATE );
        var body = variables.validationHelper.getJsonBody();
        var result = variables.workflowService.createWorkflow(
            body = body,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function update( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.WORKFLOW_UPDATE );
        var workflowId = val( arguments.rc.id ?: 0 );
        if ( workflowId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid workflow ID" ), 400 );
            return;
        }
        var body = variables.validationHelper.getJsonBody();
        var result = variables.workflowService.updateWorkflow(
            workflowId = workflowId,
            body = body,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function createVersion( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.WORKFLOW_UPDATE );
        var workflowId = val( arguments.rc.id ?: 0 );
        if ( workflowId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid workflow ID" ), 400 );
            return;
        }
        var result = variables.workflowService.createVersion(
            workflowId = workflowId,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function publish( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.WORKFLOW_UPDATE );
        var workflowId = val( arguments.rc.id ?: 0 );
        var versionId = val( arguments.rc.versionId ?: 0 );
        if ( workflowId <= 0 || versionId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid workflow or version ID" ), 400 );
            return;
        }
        var result = variables.workflowService.publishVersion(
            workflowId = workflowId,
            versionId = versionId,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function archive( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.WORKFLOW_UPDATE );
        var workflowId = val( arguments.rc.id ?: 0 );
        var versionId = val( arguments.rc.versionId ?: 0 );
        if ( workflowId <= 0 || versionId <= 0 ) {
            variables.fw.renderData( "json", variables.responseHandler.buildError( message = "Invalid workflow or version ID" ), 400 );
            return;
        }
        var result = variables.workflowService.archiveVersion(
            workflowId = workflowId,
            versionId = versionId,
            auth = request.auth,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

}
