output "sql_server_fqdn" {
  description = "Fully qualified domain name of the Azure SQL Server"
  value       = azurerm_mssql_server.sql.fully_qualified_domain_name
}

output "database_name" {
  description = "Name of the created SQL database"
  value       = azurerm_mssql_database.db.name
}

output "sql_admin_login" {
  description = "Administrator login for the SQL Server"
  value       = var.sql_admin_login
}
