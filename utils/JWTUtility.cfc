component output="false" {

    public string function signToken(
        required struct payload,
        required string secret,
        numeric ttlSeconds = 900,
        string issuer = "WorkflowApprovalAPI"
    ) {
        var nowEpoch = getUtcEpochSeconds();
        var claims = duplicate( arguments.payload );
        claims[ "iss" ] = arguments.issuer;
        claims[ "iat" ] = nowEpoch;
        claims[ "exp" ] = nowEpoch + arguments.ttlSeconds;

        var header = {
            "alg" : "HS256",
            "typ" : "JWT"
        };

        var encodedHeader = base64UrlEncodeString( serializeJSON( header ) );
        var encodedPayload = base64UrlEncodeString( serializeJSON( claims ) );
        var signingInput = encodedHeader & "." & encodedPayload;
        var signature = signHmacSha256( signingInput, arguments.secret );

        return signingInput & "." & signature;
    }

    public struct function verifyToken(
        required string token,
        required string secret
    ) {
        var parts = listToArray( arguments.token, ".", true );
        if ( arrayLen( parts ) != 3 ) {
            return { "valid" : false, "error" : "Malformed JWT token" };
        }

        var encodedHeader = parts[ 1 ];
        var encodedPayload = parts[ 2 ];
        var providedSignature = parts[ 3 ];

        try {
            var headerJson = base64UrlDecodeToString( encodedHeader );
            var header = deserializeJSON( headerJson );
            if ( !isStruct( header ) || ( header.alg ?: "" ) != "HS256" ) {
                return { "valid" : false, "error" : "Unsupported JWT algorithm" };
            }

            var signingInput = encodedHeader & "." & encodedPayload;
            var expectedSignature = signHmacSha256( signingInput, arguments.secret );

            var messageDigest = createObject( "java", "java.security.MessageDigest" );
            var sigMatch = messageDigest.isEqual(
                charsetDecode( expectedSignature, "utf-8" ),
                charsetDecode( providedSignature, "utf-8" )
            );

            if ( !sigMatch ) {
                return { "valid" : false, "error" : "Invalid token signature" };
            }

            var payloadJson = base64UrlDecodeToString( encodedPayload );
            var claims = deserializeJSON( payloadJson );
            if ( !isStruct( claims ) ) {
                return { "valid" : false, "error" : "Invalid token payload" };
            }

            var nowEpoch = getUtcEpochSeconds();
            if ( !structKeyExists( claims, "exp" ) || val( claims.exp ) <= nowEpoch ) {
                return { "valid" : false, "error" : "Token has expired" };
            }

            return { "valid" : true, "payload" : claims };
        } catch ( any e ) {
            return { "valid" : false, "error" : "Invalid token" };
        }
    }

    public string function generateRefreshToken() {
        var secureRandom = createObject( "java", "java.security.SecureRandom" ).init();
        var bytes = createObject( "java", "java.lang.reflect.Array" ).newInstance(
            createObject( "java", "java.lang.Byte" ).TYPE,
            javacast( "int", 48 )
        );
        secureRandom.nextBytes( bytes );
        return base64UrlEncodeBinary( bytes );
    }

    public string function hashToken( required string rawToken ) {
        return lCase( hash( arguments.rawToken, "SHA-256", "utf-8" ) );
    }

    public numeric function getUtcEpochSeconds() {
        return int( createObject( "java", "java.lang.System" ).currentTimeMillis() / 1000 );
    }

    private string function signHmacSha256(
        required string data,
        required string secret
    ) {
        var hexMac = hmac( arguments.data, arguments.secret, "HMACSHA256", "utf-8" );
        var binMac = binaryDecode( hexMac, "hex" );
        return base64UrlEncodeBinary( binMac );
    }

    private string function base64UrlEncodeString( required string input ) {
        return base64UrlEncodeBinary( charsetDecode( arguments.input, "utf-8" ) );
    }

    private string function base64UrlEncodeBinary( required any bin ) {
        var encoded = binaryEncode( arguments.bin, "base64" );
        encoded = replace( encoded, "+", "-", "all" );
        encoded = replace( encoded, "/", "_", "all" );
        encoded = replace( encoded, "=", "", "all" );
        return encoded;
    }

    private string function base64UrlDecodeToString( required string input ) {
        var b64 = replace( arguments.input, "-", "+", "all" );
        b64 = replace( b64, "_", "/", "all" );
        var modLen = len( b64 ) mod 4;
        if ( modLen == 2 ) {
            b64 &= "==";
        } else if ( modLen == 3 ) {
            b64 &= "=";
        }
        return charsetEncode( binaryDecode( b64, "base64" ), "utf-8" );
    }

}
