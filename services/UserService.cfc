component accessors="true" output="false" {

    property name="userModel";
    property name="roleModel";
    property name="auditService";
    property name="passwordUtility";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public struct function listUsers( required struct rc ) {
        var paging = variables.validationHelper.parsePagination(
            rc = arguments.rc,
            defaultLimit = variables.appConstants.DEFAULT_LIMIT,
            maxLimit = variables.appConstants.MAX_LIMIT
        );

        var result = variables.userModel.listUsers(
            page = paging.page,
            limit = paging.limit,
            search = arguments.rc.search ?: "",
            departmentId = val( arguments.rc.departmentId ?: 0 ),
            isActive = arguments.rc.isActive ?: ""
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildPaginated(
                data = result.rows,
                page = paging.page,
                limit = paging.limit,
                totalRecords = result.totalRecords,
                message = "Users retrieved successfully"
            )
        };
    }

    public struct function listInactiveUsers( required struct rc ) {
        var paging = variables.validationHelper.parsePagination(
            rc = arguments.rc,
            defaultLimit = variables.appConstants.DEFAULT_LIMIT,
            maxLimit = variables.appConstants.MAX_LIMIT
        );

        var result = variables.userModel.listInactiveUsers(
            page = paging.page,
            limit = paging.limit,
            search = arguments.rc.search ?: "",
            departmentId = val( arguments.rc.departmentId ?: 0 )
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildPaginated(
                data = result.rows,
                page = paging.page,
                limit = paging.limit,
                totalRecords = result.totalRecords,
                message = "Inactive users retrieved successfully"
            )
        };
    }

    public struct function getUser( required numeric userId ) {
        var user = variables.userModel.findById( arguments.userId );
        if ( structIsEmpty( user ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "User not found" )
            };
        }

        user[ "roles" ] = variables.userModel.getUserRoleObjects( arguments.userId );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = user,
                message = "User retrieved successfully"
            )
        };
    }

    public struct function createUser(
        required struct body,
        required numeric actorUserId,
        string ipAddress = ""
    ) {
        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "firstName", "lastName", "email", "password", "employeeCode", "phoneNumber" ]
        );

        if ( structKeyExists( arguments.body, "email" ) && len( trim( arguments.body.email ) ) ) {
            if ( !variables.validationHelper.isValidEmail( arguments.body.email ) ) {
                errors[ "email" ] = "Invalid email format";
            } else if ( variables.userModel.emailExists( arguments.body.email ) ) {
                errors[ "email" ] = "Email address is already registered";
            }
        }

        if ( structKeyExists( arguments.body, "employeeCode" ) && len( trim( arguments.body.employeeCode ) ) ) {
            if ( variables.userModel.employeeCodeExists( arguments.body.employeeCode ) ) {
                errors[ "employeeCode" ] = "Employee code is already in use";
            }
        }

        if ( structKeyExists( arguments.body, "password" ) && len( arguments.body.password ) ) {
            structAppend( errors, variables.validationHelper.validatePasswordStrength( arguments.body.password ), true );
        }

        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = errors
                )
            };
        }

        var roleIdsToAssign = [];
        if ( structKeyExists( arguments.body, "roleIds" ) && isArray( arguments.body.roleIds ) && !arrayIsEmpty( arguments.body.roleIds ) ) {
            var validRoles = variables.roleModel.getRolesByIds( arguments.body.roleIds );
            if ( arrayLen( validRoles ) != arrayLen( arguments.body.roleIds ) ) {
                return {
                    "statusCode" : 400,
                    "payload" : variables.responseHandler.buildError(
                        message = "Validation failed",
                        errors = { "roleIds" : "One or more specified roles do not exist or are inactive" }
                    )
                };
            }
            for ( var r in validRoles ) {
                arrayAppend( roleIdsToAssign, r.roleId );
            }
        } else {
            var defaultRole = variables.roleModel.findByName( variables.appConstants.ROLES.EMPLOYEE );
            if ( !structIsEmpty( defaultRole ) ) {
                arrayAppend( roleIdsToAssign, defaultRole.roleId );
            }
        }

        var userPayload = duplicate( arguments.body );
        userPayload[ "passwordHash" ] = variables.passwordUtility.hashPassword( arguments.body.password );

        var newUserId = variables.userModel.createUser( userPayload );
        if ( !arrayIsEmpty( roleIdsToAssign ) ) {
            variables.userModel.replaceUserRoles( newUserId, roleIdsToAssign );
        }

        var createdUser = variables.userModel.findById( newUserId );
        createdUser[ "roles" ] = variables.userModel.getUserRoleObjects( newUserId );

        variables.auditService.record(
            userId = arguments.actorUserId,
            entityName = "User",
            entityId = toString( newUserId ),
            action = "CREATE",
            newValues = {
                "email" : createdUser.email,
                "firstName" : createdUser.firstName,
                "lastName" : createdUser.lastName,
                "roleIds" : roleIdsToAssign
            },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 201,
            "payload" : variables.responseHandler.buildSuccess(
                data = createdUser,
                message = "User created successfully"
            )
        };
    }

    public struct function updateUser(
        required numeric userId,
        required struct body,
        required numeric actorUserId,
        string ipAddress = ""
    ) {
        var existingUser = variables.userModel.findById( arguments.userId );
        if ( structIsEmpty( existingUser ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "User not found" )
            };
        }

        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "firstName", "lastName", "employeeCode", "phoneNumber" ]
        );

        if ( structKeyExists( arguments.body, "employeeCode" ) && len( trim( arguments.body.employeeCode ) ) ) {
            if ( variables.userModel.employeeCodeExists( arguments.body.employeeCode, arguments.userId ) ) {
                errors[ "employeeCode" ] = "Employee code is already in use";
            }
        }

        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = errors
                )
            };
        }

        var updatePayload = {
            "firstName" : arguments.body.firstName,
            "lastName" : structKeyExists( arguments.body, "lastName" ) ? ( arguments.body.lastName ?: "" ) : ( existingUser.lastName ?: "" ),
            "departmentId" : structKeyExists( arguments.body, "departmentId" ) ? ( arguments.body.departmentId ?: "" ) : ( existingUser.departmentId ?: "" ),
            "managerId" : structKeyExists( arguments.body, "managerId" ) ? ( arguments.body.managerId ?: "" ) : ( existingUser.managerId ?: "" ),
            "employeeCode" : structKeyExists( arguments.body, "employeeCode" ) ? ( arguments.body.employeeCode ?: "" ) : ( existingUser.employeeCode ?: "" ),
            "phoneNumber" : structKeyExists( arguments.body, "phoneNumber" ) ? ( arguments.body.phoneNumber ?: "" ) : ( existingUser.phoneNumber ?: "" ),
            "address" : structKeyExists( arguments.body, "address" ) ? ( arguments.body.address ?: "" ) : ( existingUser.address ?: "" ),
            "pincode" : structKeyExists( arguments.body, "pincode" ) ? ( arguments.body.pincode ?: "" ) : ( existingUser.pincode ?: "" ),
            "isActive" : structKeyExists( arguments.body, "isActive" ) ? arguments.body.isActive : existingUser.isActive
        };

        variables.userModel.updateUser( arguments.userId, updatePayload );
        var updatedUser = variables.userModel.findById( arguments.userId );
        updatedUser[ "roles" ] = variables.userModel.getUserRoleObjects( arguments.userId );

        variables.auditService.record(
            userId = arguments.actorUserId,
            entityName = "User",
            entityId = toString( arguments.userId ),
            action = "UPDATE",
            oldValues = existingUser,
            newValues = updatedUser,
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = updatedUser,
                message = "User updated successfully"
            )
        };
    }

    public struct function deactivateUser(
        required numeric userId,
        required numeric actorUserId,
        string ipAddress = ""
    ) {
        if ( arguments.userId == arguments.actorUserId ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "You cannot deactivate your own account"
                )
            };
        }

        var existingUser = variables.userModel.findById( arguments.userId );
        if ( structIsEmpty( existingUser ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "User not found" )
            };
        }

        variables.userModel.deactivateUser( arguments.userId );
        variables.userModel.revokeAllUserRefreshTokens( arguments.userId );

        variables.auditService.record(
            userId = arguments.actorUserId,
            entityName = "User",
            entityId = toString( arguments.userId ),
            action = "DEACTIVATE",
            oldValues = { "isActive" : existingUser.isActive },
            newValues = { "isActive" : false },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = { "userId" : arguments.userId, "isActive" : false },
                message = "User deactivated successfully"
            )
        };
    }

    public struct function hardDeleteUser(
        required numeric userId,
        required numeric actorUserId,
        string ipAddress = ""
    ) {
        if ( arguments.userId == arguments.actorUserId ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "You cannot delete your own account"
                )
            };
        }

        var existingUser = variables.userModel.findById( arguments.userId );
        if ( structIsEmpty( existingUser ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "User not found" )
            };
        }

        if ( existingUser.isActive ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Only inactive users can be permanently deleted"
                )
            };
        }

        try {
            variables.userModel.hardDeleteUser( arguments.userId );
        } catch ( any e ) {
            return {
                "statusCode" : 409,
                "payload" : variables.responseHandler.buildError(
                    message = "Cannot permanently delete user because they have associated requests, approvals, or workflows"
                )
            };
        }

        variables.auditService.record(
            userId = arguments.actorUserId,
            entityName = "User",
            entityId = toString( arguments.userId ),
            action = "HARD_DELETE",
            oldValues = existingUser,
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = { "userId" : arguments.userId },
                message = "User permanently deleted"
            )
        };
    }

    public struct function assignRoles(
        required numeric userId,
        required struct body,
        required numeric actorUserId,
        string ipAddress = ""
    ) {
        var existingUser = variables.userModel.findById( arguments.userId );
        if ( structIsEmpty( existingUser ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "User not found" )
            };
        }

        if ( !structKeyExists( arguments.body, "roleIds" ) || !isArray( arguments.body.roleIds ) || arrayIsEmpty( arguments.body.roleIds ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "roleIds" : "roleIds must be a non-empty array of role IDs" }
                )
            };
        }

        var validRoles = variables.roleModel.getRolesByIds( arguments.body.roleIds );
        if ( arrayLen( validRoles ) != arrayLen( arguments.body.roleIds ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "roleIds" : "One or more specified roles do not exist or are inactive" }
                )
            };
        }

        var oldRoles = variables.userModel.getUserRoleObjects( arguments.userId );
        var cleanRoleIds = [];
        for ( var r in validRoles ) {
            arrayAppend( cleanRoleIds, r.roleId );
        }

        variables.userModel.replaceUserRoles( arguments.userId, cleanRoleIds );
        var newRoles = variables.userModel.getUserRoleObjects( arguments.userId );

        variables.auditService.record(
            userId = arguments.actorUserId,
            entityName = "User",
            entityId = toString( arguments.userId ),
            action = "ASSIGN_ROLES",
            oldValues = oldRoles,
            newValues = newRoles,
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = {
                    "userId" : arguments.userId,
                    "roles" : newRoles
                },
                message = "User roles updated successfully"
            )
        };
    }

}
