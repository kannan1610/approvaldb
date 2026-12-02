component accessors="true" output="false" {

    property name="workflowModel";
    property name="auditService";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public struct function listWorkflows( required struct rc ) {
        var status = trim( arguments.rc.status ?: "" );
        var workflows = variables.workflowModel.listAllWorkflows( status );
        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = workflows,
                message = "Workflows retrieved successfully"
            )
        };
    }

    public struct function getWorkflow( required numeric workflowId ) {
        var wf = variables.workflowModel.getWorkflowById( arguments.workflowId );
        if ( structIsEmpty( wf ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Workflow not found" )
            };
        }
        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = wf,
                message = "Workflow retrieved successfully"
            )
        };
    }

    public struct function listRoles() {
        var roles = variables.workflowModel.listRoles();
        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = roles,
                message = "Roles retrieved successfully"
            )
        };
    }

    public struct function createWorkflow(
        required struct body,
        required struct auth,
        string ipAddress = ""
    ) {
        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "workflowName", "workflowCode" ]
        );

        var code = uCase( trim( arguments.body.workflowCode ?: "" ) );
        if ( len( code ) && !reFind( "^[A-Z0-9_]{2,40}$", code ) ) {
            errors[ "workflowCode" ] = "Workflow code must be 2-40 uppercase letters, digits, or underscores";
        } else if ( len( code ) && variables.workflowModel.workflowCodeExists( code ) ) {
            errors[ "workflowCode" ] = "Workflow code already exists";
        }

        var steps = isArray( arguments.body.steps ?: "" ) ? arguments.body.steps : [];
        validateSteps( steps, errors );

        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = errors
                )
            };
        }

        var newId = variables.workflowModel.createWorkflow(
            workflowName = arguments.body.workflowName,
            workflowCode = code,
            description = arguments.body.description ?: "",
            createdBy = arguments.auth.userId,
            steps = steps
        );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "Workflow",
            entityId = toString( newId ),
            action = "CREATE",
            newValues = { "workflowCode" : code, "workflowName" : arguments.body.workflowName, "stepCount" : arrayLen( steps ) },
            ipAddress = arguments.ipAddress
        );

        var created = variables.workflowModel.getWorkflowById( newId );
        return {
            "statusCode" : 201,
            "payload" : variables.responseHandler.buildSuccess(
                data = created,
                message = "Workflow created successfully"
            )
        };
    }

    public struct function updateWorkflow(
        required numeric workflowId,
        required struct body,
        required struct auth,
        string ipAddress = ""
    ) {
        var existing = variables.workflowModel.getWorkflowById( arguments.workflowId );
        if ( structIsEmpty( existing ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Workflow not found" )
            };
        }

        var targetVersionId = val( arguments.body.workflowVersionId ?: 0 );
        var draftVersion = {};
        for ( var v in existing.versions ) {
            if ( ( targetVersionId > 0 && v.workflowVersionId == targetVersionId ) || ( targetVersionId == 0 && v.versionStatus == "DRAFT" ) ) {
                draftVersion = v;
                break;
            }
        }

        if ( structIsEmpty( draftVersion ) || draftVersion.versionStatus != "DRAFT" ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Only DRAFT workflow versions can be edited. Create a new draft version first."
                )
            };
        }

        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "workflowName" ]
        );
        var steps = isArray( arguments.body.steps ?: "" ) ? arguments.body.steps : [];
        validateSteps( steps, errors );

        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = errors
                )
            };
        }

        variables.workflowModel.updateDraftVersion(
            workflowId = arguments.workflowId,
            versionId = draftVersion.workflowVersionId,
            workflowName = arguments.body.workflowName,
            description = arguments.body.description ?: "",
            steps = steps
        );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "WorkflowVersion",
            entityId = toString( draftVersion.workflowVersionId ),
            action = "UPDATE",
            newValues = { "workflowName" : arguments.body.workflowName, "stepCount" : arrayLen( steps ) },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = variables.workflowModel.getWorkflowById( arguments.workflowId ),
                message = "Workflow draft updated successfully"
            )
        };
    }

    public struct function createVersion(
        required numeric workflowId,
        required struct auth,
        string ipAddress = ""
    ) {
        var existing = variables.workflowModel.getWorkflowById( arguments.workflowId );
        if ( structIsEmpty( existing ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Workflow not found" )
            };
        }

        for ( var v in existing.versions ) {
            if ( v.versionStatus == "DRAFT" ) {
                return {
                    "statusCode" : 409,
                    "payload" : variables.responseHandler.buildError(
                        message = "A DRAFT version already exists for this workflow"
                    )
                };
            }
        }

        var createdVer = variables.workflowModel.createDraftVersion( arguments.workflowId, arguments.auth.userId );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "WorkflowVersion",
            entityId = toString( createdVer.workflowVersionId ),
            action = "CREATE_VERSION",
            newValues = createdVer,
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 201,
            "payload" : variables.responseHandler.buildSuccess(
                data = variables.workflowModel.getWorkflowById( arguments.workflowId ),
                message = "New draft version created successfully"
            )
        };
    }

    public struct function publishVersion(
        required numeric workflowId,
        required numeric versionId,
        required struct auth,
        string ipAddress = ""
    ) {
        var existing = variables.workflowModel.getWorkflowById( arguments.workflowId );
        if ( structIsEmpty( existing ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Workflow not found" )
            };
        }

        var targetVer = {};
        for ( var v in existing.versions ) {
            if ( v.workflowVersionId == arguments.versionId ) {
                targetVer = v;
                break;
            }
        }
        if ( structIsEmpty( targetVer ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Workflow version not found" )
            };
        }
        if ( arrayIsEmpty( targetVer.steps ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = "Cannot publish a workflow version with no steps" )
            };
        }

        variables.workflowModel.publishVersion( arguments.workflowId, arguments.versionId );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "WorkflowVersion",
            entityId = toString( arguments.versionId ),
            action = "PUBLISH",
            newValues = { "workflowId" : arguments.workflowId, "versionNumber" : targetVer.versionNumber },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = variables.workflowModel.getWorkflowById( arguments.workflowId ),
                message = "Workflow version published successfully"
            )
        };
    }

    public struct function archiveVersion(
        required numeric workflowId,
        required numeric versionId,
        required struct auth,
        string ipAddress = ""
    ) {
        var existing = variables.workflowModel.getWorkflowById( arguments.workflowId );
        if ( structIsEmpty( existing ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Workflow not found" )
            };
        }

        variables.workflowModel.archiveVersion( arguments.workflowId, arguments.versionId );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "WorkflowVersion",
            entityId = toString( arguments.versionId ),
            action = "ARCHIVE",
            newValues = { "workflowId" : arguments.workflowId },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = variables.workflowModel.getWorkflowById( arguments.workflowId ),
                message = "Workflow version archived successfully"
            )
        };
    }

    private void function validateSteps(
        required array steps,
        required struct errors
    ) {
        if ( arrayIsEmpty( arguments.steps ) ) {
            arguments.errors[ "steps" ] = "At least one approval step is required";
            return;
        }
        var idx = 1;
        for ( var s in arguments.steps ) {
            if ( !isStruct( s ) || !len( trim( s.stepName ?: "" ) ) ) {
                arguments.errors[ "steps" ] = "Step #idx# requires a stepName";
                return;
            }
            var aType = uCase( trim( s.approverType ?: "MANAGER" ) );
            if ( !listFindNoCase( "USER,ROLE,MANAGER", aType ) ) {
                arguments.errors[ "steps" ] = "Step #idx# has invalid approverType";
                return;
            }
            if ( aType == "ROLE" && val( s.approverRoleId ?: 0 ) <= 0 ) {
                arguments.errors[ "steps" ] = "Step #idx# requires approverRoleId when approverType is ROLE";
                return;
            }
            if ( aType == "USER" && val( s.approverUserId ?: 0 ) <= 0 ) {
                arguments.errors[ "steps" ] = "Step #idx# requires approverUserId when approverType is USER";
                return;
            }
            idx++;
        }
    }

}
