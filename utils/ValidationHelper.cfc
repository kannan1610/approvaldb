component output="false" {

    public struct function getJsonBody() {
        var httpData = getHTTPRequestData();
        var rawBody = "";

        if ( isBinary( httpData.content ) ) {
            rawBody = charsetEncode( httpData.content, "utf-8" );
        } else if ( isSimpleValue( httpData.content ) ) {
            rawBody = trim( httpData.content );
        }

        if ( !len( rawBody ) ) {
            return {};
        }

        try {
            var parsed = deserializeJSON( rawBody );
            return isStruct( parsed ) ? parsed : {};
        } catch ( any e ) {
            return {};
        }
    }

    public struct function validateRequiredFields(
        required struct data,
        required array requiredFields
    ) {
        var errors = {};
        for ( var field in arguments.requiredFields ) {
            if (
                !structKeyExists( arguments.data, field ) ||
                ( isSimpleValue( arguments.data[ field ] ) && !len( trim( arguments.data[ field ] ) ) )
            ) {
                errors[ field ] = field & " is required";
            }
        }
        return errors;
    }

    public boolean function isValidEmail( required string email ) {
        return isValid( "email", trim( arguments.email ) );
    }

    public struct function validatePasswordStrength( required string password ) {
        var errors = {};
        if ( len( arguments.password ) < 8 ) {
            errors[ "password" ] = "Password must be at least 8 characters long";
        }
        return errors;
    }

    public struct function parsePagination(
        struct rc = {},
        numeric defaultLimit = 10,
        numeric maxLimit = 100
    ) {
        var page = val( arguments.rc.page ?: 1 );
        var limit = val( arguments.rc.limit ?: arguments.defaultLimit );

        if ( page < 1 ) {
            page = 1;
        }
        if ( limit < 1 ) {
            limit = arguments.defaultLimit;
        }
        if ( limit > arguments.maxLimit ) {
            limit = arguments.maxLimit;
        }

        return {
            "page" : int( page ),
            "limit" : int( limit ),
            "offset" : int( ( page - 1 ) * limit )
        };
    }

}
