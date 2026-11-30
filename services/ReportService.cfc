component accessors="true" output="false" {

    property name="reportModel";
    property name="auditModel";
    property name="validationHelper";
    property name="responseHandler";
    property name="appConstants";

    public struct function getApprovalsReport() {
        var summary = variables.reportModel.getApprovalSummary();
        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildSuccess(
                data = summary,
                message = "Approval report retrieved successfully"
            )
        };
    }

    public struct function getAuditLogs( required struct rc ) {
        var paging = variables.validationHelper.parsePagination(
            rc = arguments.rc,
            defaultLimit = 15,
            maxLimit = variables.appConstants.MAX_LIMIT
        );

        var result = variables.auditModel.listAuditLogs(
            page = paging.page,
            limit = paging.limit,
            entityName = arguments.rc.entityName ?: "",
            action = arguments.rc.auditAction ?: ""
        );

        return {
            "statusCode" : 200,
            "payload" : variables.responseHandler.buildPaginated(
                data = result.rows,
                page = paging.page,
                limit = paging.limit,
                totalRecords = result.totalRecords,
                message = "Audit logs retrieved successfully"
            )
        };
    }

}
