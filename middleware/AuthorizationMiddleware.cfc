component accessors="true" output="false" {

    property name="responseHandler";

    public void function requirePermission( required string permissionName ) {
        if ( !structKeyExists( request, "auth" ) || !structKeyExists( request.auth, "permissions" ) ) {
            variables.responseHandler.sendError(
                message = "Authentication context not found.",
                statusCode = 401
            );
        }

        if ( !arrayFindNoCase( request.auth.permissions, arguments.permissionName ) ) {
            variables.responseHandler.sendError(
                message = "Forbidden. Missing required permission: " & arguments.permissionName,
                statusCode = 403
            );
        }
    }

    public void function requireAnyRole( required array roleNames ) {
        if ( !structKeyExists( request, "auth" ) || !structKeyExists( request.auth, "roles" ) ) {
            variables.responseHandler.sendError(
                message = "Authentication context not found.",
                statusCode = 401
            );
        }

        for ( var role in arguments.roleNames ) {
            if ( arrayFindNoCase( request.auth.roles, role ) ) {
                return;
            }
        }

        variables.responseHandler.sendError(
            message = "Forbidden. Insufficient role privileges.",
            statusCode = 403
        );
    }

}
