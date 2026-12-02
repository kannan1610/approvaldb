component accessors="true" output="false" {

    property name="fw";
    property name="userService";
    property name="authorizationMiddleware";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public void function index( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_VIEW );
        var result = variables.userService.listUsers( arguments.rc );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function inactive( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_VIEW );
        var result = variables.userService.listInactiveUsers( arguments.rc );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function show( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_VIEW );
        var userId = val( arguments.rc.id ?: 0 );
        if ( userId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid user ID" ),
                400
            );
            return;
        }

        var result = variables.userService.getUser( userId );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function create( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_CREATE );
        var body = variables.validationHelper.getJsonBody();
        var result = variables.userService.createUser(
            body = body,
            actorUserId = request.auth.userId,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function update( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_UPDATE );
        var userId = val( arguments.rc.id ?: 0 );
        if ( userId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid user ID" ),
                400
            );
            return;
        }

        var body = variables.validationHelper.getJsonBody();
        var result = variables.userService.updateUser(
            userId = userId,
            body = body,
            actorUserId = request.auth.userId,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function deactivate( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_UPDATE );
        variables.authorizationMiddleware.requireAnyRole( [ variables.appConstants.ROLES.ADMIN ] );
        var userId = val( arguments.rc.id ?: 0 );
        if ( userId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid user ID" ),
                400
            );
            return;
        }

        var result = variables.userService.deactivateUser(
            userId = userId,
            actorUserId = request.auth.userId,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function hardDelete( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_UPDATE );
        variables.authorizationMiddleware.requireAnyRole( [ variables.appConstants.ROLES.ADMIN ] );
        var userId = val( arguments.rc.id ?: 0 );
        if ( userId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid user ID" ),
                400
            );
            return;
        }

        var result = variables.userService.hardDeleteUser(
            userId = userId,
            actorUserId = request.auth.userId,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function assignRoles( required struct rc ) {
        variables.authorizationMiddleware.requirePermission( variables.appConstants.PERMISSIONS.USER_UPDATE );
        var userId = val( arguments.rc.id ?: 0 );
        if ( userId <= 0 ) {
            variables.fw.renderData(
                "json",
                variables.responseHandler.buildError( message = "Invalid user ID" ),
                400
            );
            return;
        }

        var body = variables.validationHelper.getJsonBody();
        var result = variables.userService.assignRoles(
            userId = userId,
            body = body,
            actorUserId = request.auth.userId,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

}
