component accessors="true" output="false" {

    property name="jwtUtility";
    property name="responseHandler";
    property name="userModel";
    property name="appSettings";

    public void function authenticate( required string action ) {
        var publicActions = [
            "auth.health",
            "auth.login",
            "auth.refresh",
            "auth.preflight"
        ];

        if ( arrayFindNoCase( publicActions, arguments.action ) ) {
            return;
        }

        var token = extractBearerToken();
        if ( !len( token ) ) {
            variables.responseHandler.sendError(
                message = "Authentication required. Missing Bearer token.",
                statusCode = 401
            );
        }

        var verification = variables.jwtUtility.verifyToken(
            token = token,
            secret = variables.appSettings.jwtSecret
        );

        if ( !verification.valid ) {
            variables.responseHandler.sendError(
                message = verification.error ?: "Invalid or expired token.",
                statusCode = 401
            );
        }

        var userId = val( verification.payload.sub ?: 0 );
        if ( userId <= 0 ) {
            variables.responseHandler.sendError(
                message = "Invalid token subject.",
                statusCode = 401
            );
        }

        var user = variables.userModel.findById( userId );
        if ( structIsEmpty( user ) || !user.isActive ) {
            variables.responseHandler.sendError(
                message = "User account is inactive or does not exist.",
                statusCode = 401
            );
        }

        var roles = variables.userModel.getUserRoles( userId );
        var permissions = variables.userModel.getUserPermissions( userId );

        request.auth = {
            "userId" : user.userId,
            "email" : user.email,
            "firstName" : user.firstName,
            "lastName" : user.lastName,
            "departmentId" : user.departmentId,
            "roles" : roles,
            "permissions" : permissions
        };
    }

    private string function extractBearerToken() {
        var headers = getHTTPRequestData().headers;
        var authHeader = "";

        for ( var key in headers ) {
            if ( lCase( key ) == "authorization" ) {
                authHeader = trim( headers[ key ] );
                break;
            }
        }

        if ( left( authHeader, 7 ) == "Bearer " ) {
            return trim( mid( authHeader, 8, len( authHeader ) ) );
        }

        return "";
    }

}
