component output="false" {

    public any function init(
        numeric iterations = 100000,
        numeric keyLength = 256
    ) {
        variables.iterations = arguments.iterations;
        variables.keyLength = arguments.keyLength;
        return this;
    }

    public string function hashPassword( required string password ) {
        var salt = generateHexSalt( 16 );
        var derived = generatePBKDFKey(
            "PBKDF2WithHmacSHA256",
            arguments.password,
            salt,
            variables.iterations,
            variables.keyLength
        );
        return "pbkdf2_sha256$" & variables.iterations & "$" & salt & "$" & derived;
    }

    public boolean function verifyPassword(
        required string password,
        required string storedHash
    ) {
        var parts = listToArray( arguments.storedHash, "$" );
        if ( arrayLen( parts ) != 4 || parts[ 1 ] != "pbkdf2_sha256" ) {
            return false;
        }

        var iterations = val( parts[ 2 ] );
        var salt = parts[ 3 ];
        var expectedHash = parts[ 4 ];

        if ( iterations <= 0 || !len( salt ) || !len( expectedHash ) ) {
            return false;
        }

        var computedHash = generatePBKDFKey(
            "PBKDF2WithHmacSHA256",
            arguments.password,
            salt,
            iterations,
            variables.keyLength
        );

        var messageDigest = createObject( "java", "java.security.MessageDigest" );
        return messageDigest.isEqual(
            charsetDecode( expectedHash, "utf-8" ),
            charsetDecode( computedHash, "utf-8" )
        );
    }

    private string function generateHexSalt( numeric byteCount = 16 ) {
        var secureRandom = createObject( "java", "java.security.SecureRandom" ).init();
        var bytes = createObject( "java", "java.lang.reflect.Array" ).newInstance(
            createObject( "java", "java.lang.Byte" ).TYPE,
            javacast( "int", arguments.byteCount )
        );
        secureRandom.nextBytes( bytes );
        return lCase( binaryEncode( bytes, "hex" ) );
    }

}
