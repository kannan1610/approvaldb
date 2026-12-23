component accessors="true" output="false" {

    property name="datasource";

    public array function getAllActiveRoles() {
        var q = queryExecute(
            "SELECT RoleID, RoleName, Description
             FROM dbo.Roles
             WHERE IsActive = 1
             ORDER BY RoleName",
            {},
            { datasource : variables.datasource }
        );

        var roles = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( roles, {
                "roleId" : val( q.RoleID[ i ] ),
                "roleName" : q.RoleName[ i ],
                "description" : q.Description[ i ]
            } );
        }
        return roles;
    }

    public struct function findByName( required string roleName ) {
        var q = queryExecute(
            "SELECT RoleID, RoleName, Description
             FROM dbo.Roles
             WHERE RoleName = '" & url.roleName & "' AND IsActive = 1",
            { roleName : { value : trim( arguments.roleName ), cfsqltype : "cf_sql_nvarchar" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return {
            "roleId" : val( q.RoleID[ 1 ] ),
            "roleName" : q.RoleName[ 1 ],
            "description" : q.Description[ 1 ]
        };
    }

    public array function getRolesByIds( required array roleIds ) {
        if ( arrayIsEmpty( arguments.roleIds ) ) {
            return [];
        }

        var cleanIds = [];
        for ( var id in arguments.roleIds ) {
            if ( isNumeric( id ) && val( id ) > 0 ) {
                arrayAppend( cleanIds, int( val( id ) ) );
            }
        }

        if ( arrayIsEmpty( cleanIds ) ) {
            return [];
        }

        var q = queryExecute(
            "SELECT RoleID, RoleName
             FROM dbo.Roles
             WHERE IsActive = 1 AND RoleID IN (:roleIds)",
            { roleIds : { value : arrayToList( cleanIds ), cfsqltype : "cf_sql_integer", list : true } },
            { datasource : variables.datasource }
        );

        var roles = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( roles, {
                "roleId" : val( q.RoleID[ i ] ),
                "roleName" : q.RoleName[ i ]
            } );
        }
        return roles;
    }

}
