component accessors="true" output="false" {

    property name="responseHandler";
    property name="appSettings";

    public void function handleException(
        required any exception,
        string event = ""
    ) {
        var err = structKeyExists( arguments.exception, "cause" ) ? arguments.exception.cause : arguments.exception;
        var errMsg = err.message ?: "Internal server error";
        var errDetail = err.detail ?: "";

        writeLog(
            file = "WorkflowApprovalAPI_errors",
            type = "error",
            text = "Event: #arguments.event# | Message: #errMsg# | Detail: #errDetail#"
        );

        var errors = {};
        if ( ( variables.appSettings.environment ?: "production" ) == "development" ) {
            errors[ "detail" ] = errDetail;
            errors[ "type" ] = err.type ?: "";
            if ( structKeyExists( err, "tagContext" ) && isArray( err.tagContext ) && arrayLen( err.tagContext ) > 0 ) {
                errors[ "template" ] = err.tagContext[ 1 ].template ?: "";
                errors[ "line" ] = err.tagContext[ 1 ].line ?: 0;
            }
        }

        variables.responseHandler.sendError(
            message = ( variables.appSettings.environment ?: "production" ) == "development"
                ? errMsg
                : "An unexpected error occurred.",
            statusCode = 500,
            errors = errors
        );
    }

}
