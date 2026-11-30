-- 000_create_database.sql
-- Creates WorkflowApprovalDB if it does not already exist.
IF DB_ID(N'WorkflowApprovalDB') IS NULL
BEGIN
    CREATE DATABASE WorkflowApprovalDB;
END
GO

USE WorkflowApprovalDB;
GO
