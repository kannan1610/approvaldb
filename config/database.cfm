<cfscript>
// SQL Server Datasource Configuration
// Configure the datasource "WorkflowApprovalDB" in ColdFusion Administrator
// (or override via environment variables / server config).
variables.databaseConfig = {
    "datasource" : "WorkflowApprovalDB",
    "dbType" : "MSSQL",
    "defaultSchema" : "dbo"
};
</cfscript>
