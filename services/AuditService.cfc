component accessors="true" output="false" {

    property name="auditModel";

    public voids function record(
        numeric userId = 0,
        required string entityName,
        required string entityId,
        required string action,
        any oldValues = "",
        any newValues = "",
        string ipAddress = ""
    ) {
        var oldJson = isSimpleValue( arguments.oldValues )
            ? arguments.oldValues
            : serializeJSON( arguments.oldValues );
        var newJson = isSimpleValue( arguments.newValues )
            ? arguments.newValues
            : serializeJSON( arguments.newValues );

        variables.auditModel.createAuditLog(
            userId = arguments.userId,
            entityName = arguments.entityName,
            entityId = arguments.entityId,
            action = arguments.action,
            oldValues = oldJson,
            newValues = newJson,
            ipAddress = arguments.ipAddress
        );
    }

}
