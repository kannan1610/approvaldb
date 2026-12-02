component extends="framework.fw1.one" output="false" {

    this.name = "WorkflowApprovalAPI_v1";
    this.sessionManagement = false;
    this.setClientCookies = false;
    this.datasource = "WorkflowApprovalDB";

    variables.rootPath = getDirectoryFromPath( getCurrentTemplatePath() );
    this.mappings[ "/framework" ] = variables.rootPath & "framework\fw1";
    this.mappings[ "/app" ] = variables.rootPath;

    include "config/constants.cfm";
    include "config/database.cfm";
    include "config/settings.cfm";
    include "config/routes.cfm";

    this.datasource = variables.databaseConfig.datasource;

    variables.framework = {
        "defaultSection" : "auth",
        "defaultItem" : "health",
        "usingSubsystems" : false,
        "routes" : variables.apiRoutes,
        "routesCaseSensitive" : false,
        "diEngine" : "di1",
        "diLocations" : [ "/app/services", "/app/models", "/app/utils", "/app/middleware" ],
        "diConfig" : {
            "constants" : {
                "datasource" : variables.databaseConfig.datasource,
                "appConstants" : variables.appConstants,
                "appSettings" : variables.appSettings
            }
        },
        "suppressImplicitService" : true,
        "reloadApplicationOnEveryRequest" : ( variables.appSettings.environment == "development" )
    };

    public void function setupApplication() {
        var bf = getBeanFactory();
        bf.declareBean( "authController", "app.controllers.api.auth", true );
        bf.declareBean( "usersController", "app.controllers.api.users", true );
        bf.declareBean( "requestsController", "app.controllers.api.requests", true );
        bf.declareBean( "approvalsController", "app.controllers.api.approvals", true );
        bf.declareBean( "reportsController", "app.controllers.api.reports", true );
        bf.declareBean( "workflowsController", "app.controllers.api.workflows", true );
    }

    public void function setupRequest() {
        applyCorsHeaders();

        if ( uCase( cgi.request_method ?: "" ) == "OPTIONS" ) {
            var response = getPageContext().getResponse();
            response.setStatus( 204 );
            abort;
        }

        var action = getFullyQualifiedAction();
        var bf = getBeanFactory();
        var authMiddleware = bf.getBean( "authenticationMiddleware" );
        authMiddleware.authenticate( action );
    }

    public void function onError( any exception, string event ) {
        applyCorsHeaders();
        try {
            var bf = getBeanFactory();
            if ( bf.containsBean( "exceptionHandler" ) ) {
                bf.getBean( "exceptionHandler" ).handleException( arguments.exception, arguments.event );
                return;
            }
        } catch ( any innerEx ) {
            // Fallback if bean factory failed during startup
        }

        var rootEx = structKeyExists( arguments.exception, "cause" ) ? arguments.exception.cause : arguments.exception;
        var response = getPageContext().getResponse();
        response.setStatus( 500 );
        response.setContentType( "application/json; charset=utf-8" );
        writeOutput( serializeJSON( {
            "success" : false,
            "message" : rootEx.message ?: "Internal server error",
            "detail" : rootEx.detail ?: "",
            "where" : ( structKeyExists( rootEx, "tagContext" ) && arrayLen( rootEx.tagContext ) ) ? rootEx.tagContext[ 1 ].template & ":" & rootEx.tagContext[ 1 ].line : ""
        } ) );
        abort;
    }

    private void function applyCorsHeaders() {
        var headers = getHTTPRequestData().headers;
        var origin = "";
        for ( var key in headers ) {
            if ( lCase( key ) == "origin" ) {
                origin = trim( headers[ key ] );
                break;
            }
        }

        var allowedOrigins = variables.appSettings.cors.allowedOrigins;
        if ( len( origin ) && arrayFindNoCase( allowedOrigins, origin ) ) {
            var response = getPageContext().getResponse();
            response.setHeader( "Access-Control-Allow-Origin", origin );
            response.setHeader( "Vary", "Origin" );
            response.setHeader( "Access-Control-Allow-Methods", variables.appSettings.cors.allowedMethods );
            response.setHeader( "Access-Control-Allow-Headers", variables.appSettings.cors.allowedHeaders );
            response.setHeader( "Access-Control-Allow-Credentials", "true" );
            response.setHeader( "Access-Control-Max-Age", variables.appSettings.cors.maxAge ?: "86400" );
        }
    }

}
