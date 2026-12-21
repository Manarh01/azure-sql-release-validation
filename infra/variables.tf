variable "location" {
  description = "Azure region for deployment"
  type        = string
  default     = "swedencentral"
}

variable "resource_group_name" {
  description = "Name of the temporary Resource Group"
  type        = string
  default     = "rg-sql-release-validation"
}

variable "sql_admin_login" {
  description = "Administrator login for Azure SQL Server"
  type        = string
  default     = "sqladminuser"
}

variable "sql_admin_password" {
  description = "Administrator password for Azure SQL Server"
  type        = string
  sensitive   = true
}

variable "database_name" {
  description = "Name of the test SQL database"
  type        = string
  default     = "ReleaseValidationDb"
}

variable "runner_ip" {
  description = "Public IPv4 address of the GitHub Actions runner"
  type        = string
}
