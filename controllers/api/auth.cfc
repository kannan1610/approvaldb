component accessors="true" output="false" {

    property name="fw";
    property name="authService";
    property name="validationHelper";
    property name="responseHandler";

    public void function health( required struct rc ) {
        variables.fw.renderData(
            "json",
            variables.responseHandler.buildSuccess(
                data = {
                    "service" : "WorkflowApprovalAPI",
                    "status" : "healthy",
                    "timestamp" : dateTimeFormat( dateConvert( "local2Utc", now() ), "yyyy-mm-dd'T'HH:nn:ss'Z'" )
                },
                message = "API is running"
            ),
            200
        );
    }

    public void function preflight( required struct rc ) {
        variables.fw.renderData( "text", "", 204 );
    }

    public void function login( required struct rc ) {
        var body = variables.validationHelper.getJsonBody();
        var result = variables.authService.login(
            body = body,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function refresh( required struct rc ) {
        var body = variables.validationHelper.getJsonBody();
        var result = variables.authService.refresh(
            body = body,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function logout( required struct rc ) {
        var body = variables.validationHelper.getJsonBody();
        var result = variables.authService.logout(
            body = body,
            userId = request.auth.userId,
            ipAddress = cgi.remote_addr ?: ""
        );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

    public void function me( required struct rc ) {
        var result = variables.authService.getCurrentUser( userId = request.auth.userId );
        variables.fw.renderData( "json", result.payload, result.statusCode );
    }

}
