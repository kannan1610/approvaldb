component output="false" {

    public string function formatIsoUtc( required any dt ) {
        if ( !isDate( arguments.dt ) ) {
            return "";
        }
        return dateTimeFormat( arguments.dt, "yyyy-mm-dd'T'HH:nn:ss'Z'" );
    }

    public date function nowUtc() {
        return dateConvert( "local2Utc", now() );
    }

}
