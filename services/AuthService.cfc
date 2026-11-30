component accessors="true" output="false" {

    property name="userModel";
    property name="auditService";
    property name="passwordUtility";
    property name="jwtUtility";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";
    property name="appSettings";

    public struct function login(
        required struct body,
        string ipAddress = ""
    ) {
        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "email", "password" ]
        );

        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = errors
                )
            };
        }

        if ( !variables.validationHelper.isValidEmail( arguments.body.email ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "email" : "Invalid email format" }
                )
            };
        }

        var user = variables.userModel.findByEmailWithPassword( arguments.body.email );
        if (
            structIsEmpty( user ) ||
            !user.isActive ||
            !variables.passwordUtility.verifyPassword( arguments.body.password, user.passwordHash )
        ) {
            return {
                "statusCode" : 401,
                "payload" : variables.responseHandler.buildError(
                    message = "Invalid email or password"
                )
            };
        }

        var roles = variables.userModel.getUserRoles( user.userId );
        var permissions = variables.userModel.getUserPermissions( user.userId );
        var accessToken = issueAccessToken( user, roles );
        var refreshToken = issueRefreshToken( user.userId );

        structDelete( user, "passwordHash" );
        user[ "roles" ] = roles;
        user[ "permissions" ] = permissions;

        variables.auditService.record(
            userId = user.userId,
            entityName = "User",
            entityId = toString( user.userId ),
            action = "LOGIN",
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = {
                    "tokenType" : "Bearer",
                    "accessToken" : accessToken,
                    "refreshToken" : refreshToken,
                    "expiresIn" : variables.appConstants.JWT_ACCESS_TTL_SECONDS,
                    "user" : user
                },
                message = "Login successful"
            )
        };
    }

    public struct function refresh(
        required struct body,
        string ipAddress = ""
    ) {
        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "refreshToken" ]
        );

        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = errors
                )
            };
        }

        var tokenHash = variables.jwtUtility.hashToken( trim( arguments.body.refreshToken ) );
        var storedToken = variables.userModel.findValidRefreshToken( tokenHash );

        if ( structIsEmpty( storedToken ) ) {
            return {
                "statusCode" : 401,
                "payload" : variables.responseHandler.buildError(
                    message = "Invalid or expired refresh token"
                )
            };
        }

        var user = variables.userModel.findById( storedToken.userId );
        if ( structIsEmpty( user ) || !user.isActive ) {
            variables.userModel.revokeRefreshToken( tokenHash );
            return {
                "statusCode" : 401,
                "payload" : variables.responseHandler.buildError(
                    message = "User account is inactive"
                )
            };
        }

        // Rotate refresh token
        variables.userModel.revokeRefreshToken( tokenHash );
        var roles = variables.userModel.getUserRoles( user.userId );
        var newAccessToken = issueAccessToken( user, roles );
        var newRefreshToken = issueRefreshToken( user.userId );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = {
                    "tokenType" : "Bearer",
                    "accessToken" : newAccessToken,
                    "refreshToken" : newRefreshToken,
                    "expiresIn" : variables.appConstants.JWT_ACCESS_TTL_SECONDS
                },
                message = "Token refreshed successfully"
            )
        };
    }

    public struct function logout(
        required struct body,
        required numeric userId,
        string ipAddress = ""
    ) {
        var rawRefreshToken = trim( arguments.body.refreshToken ?: "" );
        if ( len( rawRefreshToken ) ) {
            var tokenHash = variables.jwtUtility.hashToken( rawRefreshToken );
            variables.userModel.revokeRefreshToken( tokenHash );
        } else {
            variables.userModel.revokeAllUserRefreshTokens( arguments.userId );
        }

        variables.auditService.record(
            userId = arguments.userId,
            entityName = "User",
            entityId = toString( arguments.userId ),
            action = "LOGOUT",
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = {},
                message = "Logged out successfully"
            )
        };
    }

    public struct function getCurrentUser( required numeric userId ) {
        var user = variables.userModel.findById( arguments.userId );
        if ( structIsEmpty( user ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "User not found" )
            };
        }

        user[ "roles" ] = variables.userModel.getUserRoles( arguments.userId );
        user[ "permissions" ] = variables.userModel.getUserPermissions( arguments.userId );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = user,
                message = "Current user retrieved successfully"
            )
        };
    }

    private string function issueAccessToken(
        required struct user,
        required array roles
    ) {
        return variables.jwtUtility.signToken(
            payload = {
                "sub" : toString( arguments.user.userId ),
                "email" : arguments.user.email,
                "roles" : arguments.roles
            },
            secret = variables.appSettings.jwtSecret,
            ttlSeconds = variables.appConstants.JWT_ACCESS_TTL_SECONDS,
            issuer = variables.appSettings.jwtIssuer
        );
    }

    private string function issueRefreshToken( required numeric userId ) {
        var rawToken = variables.jwtUtility.generateRefreshToken();
        var tokenHash = variables.jwtUtility.hashToken( rawToken );
        variables.userModel.saveRefreshToken(
            userId = arguments.userId,
            tokenHash = tokenHash,
            ttlSeconds = variables.appConstants.JWT_REFRESH_TTL_SECONDS
        );
        return rawToken;
    }

}
