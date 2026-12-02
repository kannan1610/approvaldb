component accessors="true" output="false" {

    property name="approvalModel";
    property name="auditService";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public struct function listPending(
        required struct rc,
        required struct auth
    ) {
        return listByGroup( arguments.rc, arguments.auth, "PENDING", "Pending approvals retrieved successfully" );
    }

    public struct function listCompleted(
        required struct rc,
        required struct auth
    ) {
        return listByGroup( arguments.rc, arguments.auth, "COMPLETED", "Completed approvals retrieved successfully" );
    }

    public struct function takeAction(
        required numeric approvalTaskId,
        required string actionType,
        required struct body,
        required struct auth,
        string ipAddress = ""
    ) {
        var task = variables.approvalModel.findTaskById( arguments.approvalTaskId );
        if ( structIsEmpty( task ) ) {
            return {
                "statusCode" : 404,
                "payload" : variables.responseHandler.buildError( message = "Approval task not found" )
            };
        }

        if ( task.assignedTo != arguments.auth.userId ) {
            return {
                "statusCode" : 403,
                "payload" : variables.responseHandler.buildError(
                    message = "You are not assigned to this approval task"
                )
            };
        }

        if ( task.taskStatus != "PENDING" || task.requestStatus != "PENDING" ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "This approval task is no longer pending"
                )
            };
        }

        var comments = trim( arguments.body.comments ?: "" );
        if ( ( arguments.actionType == "REJECTED" || arguments.actionType == "RETURNED" ) && !len( comments ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "comments" : "Comments are required when rejecting or returning a request" }
                )
            };
        }

        try {
            var outcome = variables.approvalModel.executeApprovalAction(
                task = task,
                actionType = arguments.actionType,
                actorUserId = arguments.auth.userId,
                comments = comments
            );

            variables.auditService.record(
                userId = arguments.auth.userId,
                entityName = "ApprovalTask",
                entityId = toString( arguments.approvalTaskId ),
                action = arguments.actionType,
                newValues = {
                    "requestNumber" : task.requestNumber,
                    "requestStatus" : outcome.requestStatus,
                    "comments" : comments
                },
                ipAddress = arguments.ipAddress
            );

            return {
                "statusCode" : 200,
                "payload" : variables.responseHandler.buildSuccess(
                    data = outcome,
                    message = "Request " & lCase( arguments.actionType ) & " successfully"
                )
            };
        } catch ( ConflictException ce ) {
            return {
                "statusCode" : 409,
                "payload" : variables.responseHandler.buildError( message = ce.message )
            };
        } catch ( BusinessException be ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError( message = be.message )
            };
        }
    }

    public struct function bulkAction(
        required struct body,
        required struct auth,
        string ipAddress = ""
    ) {
        var taskIds = isArray( arguments.body.approvalTaskIds ?: "" ) ? arguments.body.approvalTaskIds : [];
        var actionType = uCase( trim( arguments.body.action ?: "" ) );
        var comments = trim( arguments.body.comments ?: "" );

        if ( arrayIsEmpty( taskIds ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "approvalTaskIds" : "At least one approvalTaskId is required" }
                )
            };
        }

        if ( !listFindNoCase( "APPROVED,REJECTED,RETURNED", actionType ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "action" : "Action must be APPROVED, REJECTED, or RETURNED" }
                )
            };
        }

        if ( ( actionType == "REJECTED" || actionType == "RETURNED" ) && !len( comments ) ) {
            return {
                "statusCode" : 400,
                "payload" : variables.responseHandler.buildError(
                    message = "Validation failed",
                    errors = { "comments" : "Comments are required when rejecting or returning requests" }
                )
            };
        }

        var results = [];
        var succeeded = 0;
        var failed = 0;
        for ( var rawId in taskIds ) {
            var taskId = val( rawId );
            if ( taskId <= 0 ) {
                failed++;
                arrayAppend( results, { "approvalTaskId" : rawId, "success" : false, "message" : "Invalid task ID" } );
                continue;
            }
            var res = takeAction(
                approvalTaskId = taskId,
                actionType = actionType,
                body = { "comments" : comments },
                auth = arguments.auth,
                ipAddress = arguments.ipAddress
            );
            if ( res.statusCode == 200 ) {
                succeeded++;
                arrayAppend( results, { "approvalTaskId" : taskId, "success" : true, "data" : res.payload.data ?: {} } );
            } else {
                failed++;
                arrayAppend( results, { "approvalTaskId" : taskId, "success" : false, "message" : res.payload.message ?: "Failed" } );
            }
        }

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = {
                    "processed" : arrayLen( taskIds ),
                    "succeeded" : succeeded,
                    "failed" : failed,
                    "results" : results
                },
                message = "Bulk action completed (#succeeded# succeeded, #failed# failed)"
            )
        };
    }

    private struct function listByGroup(
        required struct rc,
        required struct auth,
        required string group,
        required string message
    ) {
        var paging = variables.validationHelper.parsePagination(
            rc = arguments.rc,
            defaultLimit = variables.appConstants.DEFAULT_LIMIT,
            maxLimit = variables.appConstants.MAX_LIMIT
        );

        var result = variables.approvalModel.listTasksForUser(
            userId = arguments.auth.userId,
            statusGroup = arguments.group,
            page = paging.page,
            limit = paging.limit
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildPaginated(
                data = result.rows,
                page = paging.page,
                limit = paging.limit,
                totalRecords = result.totalRecords,
                message = arguments.message
            )
        };
    }

}
