component output="false" {

    public struct function buildSuccess(
        any data = {},
        string message = "Success"
    ) {
        return {
            "success" : true,
            "message" : arguments.message,
            "data" : arguments.data
        };
    }

    public struct function buildPaginated(
        required array data,
        required numeric page,
        required numeric limit,
        required numeric totalRecords,
        string message = "Data retrieved successfully"
    ) {
        var safeLimit = arguments.limit > 0 ? arguments.limit : 10;
        var totalPages = arguments.totalRecords > 0 ? ceiling( arguments.totalRecords / safeLimit ) : 0;

        return {
            "success" : true,
            "message" : arguments.message,
            "data" : arguments.data,
            "pagination" : {
                "page" : javacast( "int", arguments.page ),
                "limit" : javacast( "int", safeLimit ),
                "totalRecords" : javacast( "int", arguments.totalRecords ),
                "totalPages" : javacast( "int", totalPages )
            }
        };
    }

    public struct function buildError(
        required string message,
        struct errors = {}
    ) {
        var payload = {
            "success" : false,
            "message" : arguments.message
        };

        if ( !structIsEmpty( arguments.errors ) ) {
            payload[ "errors" ] = arguments.errors;
        }

        return payload;
    }

    public void function sendJson(
        required struct payload,
        numeric statusCode = 200
    ) {
        var json = serializeJSON( arguments.payload );
        var response = getPageContext().getResponse();
        response.setStatus( javacast( "int", arguments.statusCode ) );
        response.setContentType( "application/json; charset=utf-8" );
        writeOutput( json );
        abort;
    }

    public void function sendError(
        required string message,
        numeric statusCode = 400,
        struct errors = {}
    ) {
        sendJson(
            payload = buildError( message = arguments.message, errors = arguments.errors ),
            statusCode = arguments.statusCode
        );
    }

}
