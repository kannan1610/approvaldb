component accessors="true" output="false" {

    property name="requestModel";
    property name="workflowModel";
    property name="auditService";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public struct function listPublishedWorkflows() {
        var workflows = variables.workflowModel.listPublishedWorkflows();
        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = workflows,
                message = "Published workflows retrieved successfully"
            )
        };
    }

    public struct function listRequests(
        required struct rc,
        required struct auth
    ) {
        var paging = variables.validationHelper.parsePagination(
            rc = arguments.rc,
            defaultLimit = variables.appConstants.DEFAULT_LIMIT,
            maxLimit = variables.appConstants.MAX_LIMIT
        );

        var canViewAll = arrayFindNoCase( arguments.auth.roles, "Admin" ) > 0
            || arrayFindNoCase( arguments.auth.roles, "Manager" ) > 0
            || arrayFindNoCase( arguments.auth.roles, "HR" ) > 0
            || arrayFindNoCase( arguments.auth.roles, "Finance" ) > 0;

        var result = variables.requestModel.listRequests(
            page = paging.page,
            limit = paging.limit,
            submittedByUserId = arguments.auth.userId,
            canViewAll = canViewAll,
            status = arguments.rc.status ?: "",
            search = arguments.rc.search ?: ""
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildPaginated(
                data = result.rows,
                page = paging.page,
                limit = paging.limit,
                totalRecords = result.totalRecords,
                message = "Requests retrieved successfully"
            )
        };
    }

    public struct function getRequest(
        required numeric requestId,
        required struct auth
    ) {
        var req = variables.requestModel.findById( arguments.requestId );
        if ( structIsEmpty( req ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Request not found" )
            };
        }

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = req,
                message = "Request retrieved successfully"
            )
        };
    }

    public struct function createRequest(
        required struct body,
        required struct auth,
        string ipAddress = ""
    ) {
        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "workflowVersionId", "requestTitle" ]
        );

        var workflowVersionId = val( arguments.body.workflowVersionId ?: 0 );
        if ( workflowVersionId <= 0 ) {
            errors[ "workflowVersionId" ] = "A valid published workflowVersionId is required";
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

        var wfVersion = variables.workflowModel.getPublishedVersionById( workflowVersionId );
        if ( structIsEmpty( wfVersion ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError(
                    message = "Published workflow version not found"
                )
            };
        }

        var firstStep = variables.workflowModel.getFirstStep( workflowVersionId );
        if ( structIsEmpty( firstStep ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Workflow has no configured approval steps"
                )
            };
        }

        var approverIds = variables.workflowModel.resolveApproversForStep(
            step = firstStep,
            submittedByUserId = arguments.auth.userId
        );

        if ( arrayIsEmpty( approverIds ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "No active approvers could be resolved for the first step"
                )
            };
        }

        var requestDataStruct = structKeyExists( arguments.body, "requestData" ) && isStruct( arguments.body.requestData )
            ? arguments.body.requestData
            : {};

        var newRequestId = variables.requestModel.createRequestWithTasks(
            requestData = {
                "workflowVersionId" : workflowVersionId,
                "submittedBy" : arguments.auth.userId,
                "requestTitle" : arguments.body.requestTitle,
                "requestDescription" : arguments.body.requestDescription ?: "",
                "requestDataJson" : serializeJSON( requestDataStruct )
            },
            firstStep = firstStep,
            approverIds = approverIds
        );

        var createdRequest = variables.requestModel.findById( newRequestId );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "ApprovalRequest",
            entityId = toString( newRequestId ),
            action = "SUBMIT",
            newValues = {
                "requestNumber" : createdRequest.requestNumber,
                "workflowVersionId" : workflowVersionId,
                "requestTitle" : createdRequest.requestTitle
            },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 201,
            "payload" : variables.responseHandler.buildSuccess(
                data = createdRequest,
                message = "Request submitted successfully"
            )
        };
    }

    public struct function cancelRequest(
        required numeric requestId,
        required struct auth,
        string ipAddress = ""
    ) {
        var req = variables.requestModel.findById( arguments.requestId );
        if ( structIsEmpty( req ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Request not found" )
            };
        }

        var isAdmin = arrayFindNoCase( arguments.auth.roles, "Admin" ) > 0;
        if ( req.submittedBy != arguments.auth.userId && !isAdmin ) {
            return {
                "statusCode" : 403,
                "payload" : variables.responseHandler.buildError(
                    message = "You can only cancel your own requests"
                )
            };
        }

        if ( req.requestStatus != "PENDING" ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Only PENDING requests can be cancelled"
                )
            };
        }

        variables.requestModel.cancelRequest( arguments.requestId );
        var updated = variables.requestModel.findById( arguments.requestId );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "ApprovalRequest",
            entityId = toString( arguments.requestId ),
            action = "CANCEL",
            oldValues = { "requestStatus" : req.requestStatus },
            newValues = { "requestStatus" : "CANCELLED" },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = updated,
                message = "Request cancelled successfully"
            )
        };
    }

    public struct function updateRequest(
        required numeric requestId,
        required struct body,
        required struct auth,
        string ipAddress = ""
    ) {
        var req = variables.requestModel.findById( arguments.requestId );
        if ( structIsEmpty( req ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Request not found" )
            };
        }

        var isAdmin = arrayFindNoCase( arguments.auth.roles, "Admin" ) > 0;
        if ( req.submittedBy != arguments.auth.userId && !isAdmin ) {
            return {
                "statusCode" : 403,
                "payload" : variables.responseHandler.buildError( message = "You can only edit your own requests" )
            };
        }

        if ( req.requestStatus != "RETURNED" ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = "Only RETURNED requests can be edited" )
            };
        }

        var errors = variables.validationHelper.validateRequiredFields(
            data = arguments.body,
            requiredFields = [ "requestTitle" ]
        );
        if ( !structIsEmpty( errors ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = "Validation failed", errors = errors )
            };
        }

        var dataJson = isStruct( arguments.body.requestData ?: "" )
            ? serializeJSON( arguments.body.requestData )
            : serializeJSON( req.requestData ?: {} );

        variables.requestModel.updateReturnedRequest(
            requestId = arguments.requestId,
            requestTitle = arguments.body.requestTitle,
            requestDescription = arguments.body.requestDescription ?: "",
            requestDataJson = dataJson
        );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "ApprovalRequest",
            entityId = toString( arguments.requestId ),
            action = "UPDATE",
            oldValues = { "requestTitle" : req.requestTitle },
            newValues = { "requestTitle" : trim( arguments.body.requestTitle ) },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = variables.requestModel.findById( arguments.requestId ),
                message = "Request updated successfully"
            )
        };
    }

    public struct function resubmitRequest(
        required numeric requestId,
        required struct auth,
        string ipAddress = ""
    ) {
        var req = variables.requestModel.findById( arguments.requestId );
        if ( structIsEmpty( req ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Request not found" )
            };
        }

        var isAdmin = arrayFindNoCase( arguments.auth.roles, "Admin" ) > 0;
        if ( req.submittedBy != arguments.auth.userId && !isAdmin ) {
            return {
                "statusCode" : 403,
                "payload" : variables.responseHandler.buildError( message = "You can only resubmit your own requests" )
            };
        }

        if ( req.requestStatus != "RETURNED" ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = "Only RETURNED requests can be resubmitted" )
            };
        }

        var firstStep = variables.workflowModel.getFirstStep( req.workflowVersionId );
        if ( structIsEmpty( firstStep ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = "Workflow has no configured approval steps" )
            };
        }

        var approverIds = variables.workflowModel.resolveApproversForStep( firstStep, req.submittedBy );
        if ( arrayIsEmpty( approverIds ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = "No active approvers could be resolved for the first step" )
            };
        }

        variables.requestModel.resubmitRequest(
            requestId = arguments.requestId,
            requestNumber = req.requestNumber,
            requestTitle = req.requestTitle,
            firstStep = firstStep,
            approverIds = approverIds
        );

        variables.auditService.record(
            userId = arguments.auth.userId,
            entityName = "ApprovalRequest",
            entityId = toString( arguments.requestId ),
            action = "RESUBMIT",
            oldValues = { "requestStatus" : "RETURNED" },
            newValues = { "requestStatus" : "PENDING", "stepOrder" : firstStep.stepOrder },
            ipAddress = arguments.ipAddress
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = variables.requestModel.findById( arguments.requestId ),
                message = "Request resubmitted successfully"
            )
        };
    }

}
