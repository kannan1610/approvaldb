component accessors="true" output="false" {

    property name="datasource";

    public struct function findById( required numeric userId ) {
        var q = queryExecute(
            "SELECT u.UserID, u.DepartmentID, d.DepartmentName, u.ManagerID,
                    u.FirstName, u.LastName, u.Email, u.EmployeeCode,
                    u.PhoneNumber, u.Address, u.Pincode, u.IsActive, u.CreatedAt, u.UpdatedAt
             FROM dbo.Users u
             LEFT JOIN dbo.Departments d ON d.DepartmentID = u.DepartmentID
             WHERE u.UserID = :userId",
            { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return mapUserRow( q, 1 );
    }

    public struct function findByEmailWithPassword( required string email ) {
        var q = queryExecute(
            "SELECT u.UserID, u.DepartmentID, d.DepartmentName, u.ManagerID,
                    u.FirstName, u.LastName, u.Email, u.PasswordHash,
                    u.EmployeeCode, u.PhoneNumber, u.Address, u.Pincode, u.IsActive, u.CreatedAt, u.UpdatedAt
             FROM dbo.Users u
             LEFT JOIN dbo.Departments d ON d.DepartmentID = u.DepartmentID
             WHERE LOWER(u.Email) = LOWER(:email)",
            { email : { value : trim( arguments.email ), cfsqltype : "cf_sql_varchar" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        var user = mapUserRow( q, 1 );
        user[ "passwordHash" ] = q.PasswordHash[ 1 ];
        return user;
    }

    public boolean function emailExists( required string email, numeric excludeUserId = 0 ) {
        var sql = "SELECT COUNT(1) AS Cnt FROM dbo.Users WHERE LOWER(Email) = LOWER(:email)";
        var params = {
            email : { value : trim( arguments.email ), cfsqltype : "cf_sql_varchar" }
        };

        if ( arguments.excludeUserId > 0 ) {
            sql &= " AND UserID <> :excludeUserId";
            params[ "excludeUserId" ] = { value : arguments.excludeUserId, cfsqltype : "cf_sql_integer" };
        }

        var q = queryExecute( sql, params, { datasource : variables.datasource } );
        return q.Cnt[ 1 ] > 0;
    }

    public boolean function employeeCodeExists( required string employeeCode, numeric excludeUserId = 0 ) {
        var sql = "SELECT COUNT(1) AS Cnt FROM dbo.Users WHERE LOWER(EmployeeCode) = LOWER(:employeeCode)";
        var params = {
            employeeCode : { value : trim( arguments.employeeCode ), cfsqltype : "cf_sql_nvarchar" }
        };

        if ( arguments.excludeUserId > 0 ) {
            sql &= " AND UserID <> :excludeUserId";
            params[ "excludeUserId" ] = { value : arguments.excludeUserId, cfsqltype : "cf_sql_integer" };
        }

        var q = queryExecute( sql, params, { datasource : variables.datasource } );
        return q.Cnt[ 1 ] > 0;
    }

    public struct function listUsers(
        numeric page = 1,
        numeric limit = 10,
        string search = "",
        numeric departmentId = 0,
        string isActive = ""
    ) {
        var whereClauses = [ "1=1" ];
        var params = {
            offset : { value : ( arguments.page - 1 ) * arguments.limit, cfsqltype : "cf_sql_integer" },
            limit  : { value : arguments.limit, cfsqltype : "cf_sql_integer" }
        };

        if ( len( trim( arguments.search ) ) ) {
            arrayAppend(
                whereClauses,
                "(u.FirstName LIKE :search OR u.LastName LIKE :search OR u.Email LIKE :search OR u.EmployeeCode LIKE :search)"
            );
            params[ "search" ] = { value : "%" & trim( arguments.search ) & "%", cfsqltype : "cf_sql_nvarchar" };
        }

        if ( arguments.departmentId > 0 ) {
            arrayAppend( whereClauses, "u.DepartmentID = :departmentId" );
            params[ "departmentId" ] = { value : arguments.departmentId, cfsqltype : "cf_sql_integer" };
        }

        if ( len( trim( arguments.isActive ) ) && isBoolean( arguments.isActive ) ) {
            var isActiveBit = ( trim( arguments.isActive ) == "1" || lCase( trim( arguments.isActive ) ) == "true" ) ? 1 : 0;
            arrayAppend( whereClauses, "u.IsActive = " & isActiveBit );
        }

        var whereSql = arrayToList( whereClauses, " AND " );

        var sql = "
            SELECT u.UserID, u.DepartmentID, d.DepartmentName, u.ManagerID,
                   u.FirstName, u.LastName, u.Email, u.EmployeeCode,
                   u.PhoneNumber, u.Address, u.Pincode, u.IsActive, u.CreatedAt, u.UpdatedAt,
                   COUNT(1) OVER() AS TotalRecords
            FROM dbo.Users u
            LEFT JOIN dbo.Departments d ON d.DepartmentID = u.DepartmentID
            WHERE #whereSql#
            ORDER BY u.UserID DESC
            OFFSET :offset ROWS FETCH NEXT :limit ROWS ONLY
        ";

        var q = queryExecute( sql, params, { datasource : variables.datasource } );
        var rows = [];
        var totalRecords = q.recordCount > 0 ? val( q.TotalRecords[ 1 ] ) : 0;

        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( rows, mapUserRow( q, i ) );
        }

        return {
            "rows" : rows,
            "totalRecords" : totalRecords
        };
    }

    public struct function listInactiveUsers(
        numeric page = 1,
        numeric limit = 10,
        string search = "",
        numeric departmentId = 0
    ) {
        return listUsers(
            page = arguments.page,
            limit = arguments.limit,
            search = arguments.search,
            departmentId = arguments.departmentId,
            isActive = "0"
        );
    }

    public numeric function createUser( required struct data ) {
        var q = queryExecute(
            "INSERT INTO dbo.Users (
                DepartmentID, ManagerID, FirstName, LastName,
                Email, PasswordHash, EmployeeCode, PhoneNumber, Address, Pincode, IsActive
             )
             OUTPUT INSERTED.UserID
             VALUES (
                :departmentId, :managerId, :firstName, :lastName,
                :email, :passwordHash, :employeeCode, :phoneNumber, :address, :pincode, 1
             )",
            {
                departmentId : {
                    value : arguments.data.departmentId ?: "",
                    cfsqltype : "cf_sql_integer",
                    null : !isNumeric( arguments.data.departmentId ?: "" ) || val( arguments.data.departmentId ) <= 0
                },
                managerId : {
                    value : arguments.data.managerId ?: "",
                    cfsqltype : "cf_sql_integer",
                    null : !isNumeric( arguments.data.managerId ?: "" ) || val( arguments.data.managerId ) <= 0
                },
                firstName : { value : trim( arguments.data.firstName ), cfsqltype : "cf_sql_nvarchar" },
                lastName : {
                    value : trim( arguments.data.lastName ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.lastName ?: "" ) )
                },
                email : { value : lCase( trim( arguments.data.email ) ), cfsqltype : "cf_sql_nvarchar" },
                passwordHash : { value : arguments.data.passwordHash, cfsqltype : "cf_sql_nvarchar" },
                employeeCode : {
                    value : trim( arguments.data.employeeCode ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.employeeCode ?: "" ) )
                },
                phoneNumber : {
                    value : trim( arguments.data.phoneNumber ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.phoneNumber ?: "" ) )
                },
                address : {
                    value : trim( arguments.data.address ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.address ?: "" ) )
                },
                pincode : {
                    value : trim( arguments.data.pincode ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.pincode ?: "" ) )
                }
            },
            { datasource : variables.datasource }
        );

        return val( q.UserID[ 1 ] );
    }

    public void function updateUser(
        required numeric userId,
        required struct data
    ) {
        queryExecute(
            "UPDATE dbo.Users
             SET DepartmentID = :departmentId,
                 ManagerID = :managerId,
                 FirstName = :firstName,
                 LastName = :lastName,
                 EmployeeCode = :employeeCode,
                 PhoneNumber = :phoneNumber,
                 Address = :address,
                 Pincode = :pincode,
                 IsActive = :isActive,
                 UpdatedAt = SYSUTCDATETIME()
             WHERE UserID = :userId",
            {
                userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" },
                departmentId : {
                    value : arguments.data.departmentId ?: "",
                    cfsqltype : "cf_sql_integer",
                    null : !isNumeric( arguments.data.departmentId ?: "" ) || val( arguments.data.departmentId ) <= 0
                },
                managerId : {
                    value : arguments.data.managerId ?: "",
                    cfsqltype : "cf_sql_integer",
                    null : !isNumeric( arguments.data.managerId ?: "" ) || val( arguments.data.managerId ) <= 0
                },
                firstName : { value : trim( arguments.data.firstName ), cfsqltype : "cf_sql_nvarchar" },
                lastName : {
                    value : trim( arguments.data.lastName ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.lastName ?: "" ) )
                },
                employeeCode : {
                    value : trim( arguments.data.employeeCode ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.employeeCode ?: "" ) )
                },
                phoneNumber : {
                    value : trim( arguments.data.phoneNumber ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.phoneNumber ?: "" ) )
                },
                address : {
                    value : trim( arguments.data.address ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.address ?: "" ) )
                },
                pincode : {
                    value : trim( arguments.data.pincode ?: "" ),
                    cfsqltype : "cf_sql_nvarchar",
                    null : !len( trim( arguments.data.pincode ?: "" ) )
                },
                isActive : { value : arguments.data.isActive ? 1 : 0, cfsqltype : "cf_sql_bit" }
            },
            { datasource : variables.datasource }
        );
    }

    public void function deactivateUser( required numeric userId ) {
        queryExecute(
            "UPDATE dbo.Users
             SET IsActive = 0,
                 UpdatedAt = SYSUTCDATETIME()
             WHERE UserID = :userId",
            { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );
    }

    public void function hardDeleteUser( required numeric userId ) {
        transaction {
            queryExecute(
                "UPDATE dbo.Users SET ManagerID = NULL WHERE ManagerID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            queryExecute(
                "UPDATE dbo.AuditLogs SET UserID = NULL WHERE UserID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            queryExecute(
                "DELETE FROM dbo.RefreshTokens WHERE UserID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            queryExecute(
                "DELETE FROM dbo.UserRoles WHERE UserID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            queryExecute(
                "DELETE FROM dbo.Notifications WHERE UserID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
            queryExecute(
                "DELETE FROM dbo.Users WHERE UserID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );
        }
    }

    public array function getUserRoles( required numeric userId ) {
        var q = queryExecute(
            "SELECT r.RoleName
             FROM dbo.UserRoles ur
             INNER JOIN dbo.Roles r ON r.RoleID = ur.RoleID
             WHERE ur.UserID = :userId AND r.IsActive = 1
             ORDER BY r.RoleName",
            { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );

        var roles = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( roles, q.RoleName[ i ] );
        }
        return roles;
    }

    public array function getUserRoleObjects( required numeric userId ) {
        var q = queryExecute(
            "SELECT r.RoleID, r.RoleName
             FROM dbo.UserRoles ur
             INNER JOIN dbo.Roles r ON r.RoleID = ur.RoleID
             WHERE ur.UserID = :userId AND r.IsActive = 1
             ORDER BY r.RoleName",
            { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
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

    public array function getUserPermissions( required numeric userId ) {
        var q = queryExecute(
            "SELECT DISTINCT p.PermissionName
             FROM dbo.UserRoles ur
             INNER JOIN dbo.Roles r ON r.RoleID = ur.RoleID
             INNER JOIN dbo.RolePermissions rp ON rp.RoleID = r.RoleID
             INNER JOIN dbo.Permissions p ON p.PermissionID = rp.PermissionID
             WHERE ur.UserID = :userId AND r.IsActive = 1
             ORDER BY p.PermissionName",
            { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );

        var permissions = [];
        for ( var i = 1; i <= q.recordCount; i++ ) {
            arrayAppend( permissions, q.PermissionName[ i ] );
        }
        return permissions;
    }

    public void function replaceUserRoles(
        required numeric userId,
        required array roleIds
    ) {
        transaction {
            queryExecute(
                "DELETE FROM dbo.UserRoles WHERE UserID = :userId",
                { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
                { datasource : variables.datasource }
            );

            for ( var roleId in arguments.roleIds ) {
                queryExecute(
                    "INSERT INTO dbo.UserRoles (UserID, RoleID) VALUES (:userId, :roleId)",
                    {
                        userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" },
                        roleId : { value : val( roleId ), cfsqltype : "cf_sql_integer" }
                    },
                    { datasource : variables.datasource }
                );
            }
        }
    }

    public void function saveRefreshToken(
        required numeric userId,
        required string tokenHash,
        required numeric ttlSeconds
    ) {
        queryExecute(
            "INSERT INTO dbo.RefreshTokens (UserID, TokenHash, ExpiresAt)
             VALUES (:userId, :tokenHash, DATEADD(SECOND, :ttlSeconds, SYSUTCDATETIME()))",
            {
                userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" },
                tokenHash : { value : arguments.tokenHash, cfsqltype : "cf_sql_nvarchar" },
                ttlSeconds : { value : arguments.ttlSeconds, cfsqltype : "cf_sql_integer" }
            },
            { datasource : variables.datasource }
        );
    }

    public struct function findValidRefreshToken( required string tokenHash ) {
        var q = queryExecute(
            "SELECT RefreshTokenID, UserID, ExpiresAt
             FROM dbo.RefreshTokens
             WHERE TokenHash = :tokenHash
               AND RevokedAt IS NULL
               AND ExpiresAt > SYSUTCDATETIME()",
            { tokenHash : { value : arguments.tokenHash, cfsqltype : "cf_sql_nvarchar" } },
            { datasource : variables.datasource }
        );

        if ( q.recordCount == 0 ) {
            return {};
        }

        return {
            "refreshTokenId" : val( q.RefreshTokenID[ 1 ] ),
            "userId" : val( q.UserID[ 1 ] ),
            "expiresAt" : q.ExpiresAt[ 1 ]
        };
    }

    public void function revokeRefreshToken( required string tokenHash ) {
        queryExecute(
            "UPDATE dbo.RefreshTokens
             SET RevokedAt = SYSUTCDATETIME()
             WHERE TokenHash = :tokenHash AND RevokedAt IS NULL",
            { tokenHash : { value : arguments.tokenHash, cfsqltype : "cf_sql_nvarchar" } },
            { datasource : variables.datasource }
        );
    }

    public void function revokeAllUserRefreshTokens( required numeric userId ) {
        queryExecute(
            "UPDATE dbo.RefreshTokens
             SET RevokedAt = SYSUTCDATETIME()
             WHERE UserID = :userId AND RevokedAt IS NULL",
            { userId : { value : arguments.userId, cfsqltype : "cf_sql_integer" } },
            { datasource : variables.datasource }
        );
    }

    private struct function mapUserRow( required query q, required numeric row ) {
        return {
            "userId" : int( val( arguments.q.UserID[ arguments.row ] ) ),
            "departmentId" : isNumeric( arguments.q.DepartmentID[ arguments.row ] ) ? int( val( arguments.q.DepartmentID[ arguments.row ] ) ) : javacast( "null", "" ),
            "departmentName" : arguments.q.DepartmentName[ arguments.row ],
            "managerId" : isNumeric( arguments.q.ManagerID[ arguments.row ] ) ? int( val( arguments.q.ManagerID[ arguments.row ] ) ) : javacast( "null", "" ),
            "firstName" : arguments.q.FirstName[ arguments.row ],
            "lastName" : arguments.q.LastName[ arguments.row ],
            "email" : arguments.q.Email[ arguments.row ],
            "employeeCode" : arguments.q.EmployeeCode[ arguments.row ],
            "phoneNumber" : arguments.q.PhoneNumber[ arguments.row ],
            "address" : arguments.q.Address[ arguments.row ],
            "pincode" : arguments.q.Pincode[ arguments.row ],
            "isActive" : arguments.q.IsActive[ arguments.row ] ? true : false,
            "createdAt" : dateTimeFormat( arguments.q.CreatedAt[ arguments.row ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ),
            "updatedAt" : isDate( arguments.q.UpdatedAt[ arguments.row ] ) ? dateTimeFormat( arguments.q.UpdatedAt[ arguments.row ], "yyyy-mm-dd'T'HH:nn:ss'Z'" ) : javacast( "null", "" )
        };
    }

}
