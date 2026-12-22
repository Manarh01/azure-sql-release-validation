# Ephemeral Azure SQL Release Validation Pipeline

![Azure SQL Release Validation Pipeline](https://github.com/Manarh01/azure-sql-release-validation/actions/workflows/release-pipeline.yml/badge.svg)

Automated, near-zero-cost CI/CD release gate for validating database schema migrations against an ephemeral **Azure SQL Database (PaaS)** instance using **Terraform**, **PowerShell**, and **GitHub Actions**.

## Architecture & Cost Optimization

Legacy database validation pipelines often rely on persistent IaaS virtual machines (e.g., Windows Server VMs with SQL Server), incurring continuous compute and storage costs. This project replaces that model with an ephemeral PaaS workflow:

* **On-Demand PaaS Provisioning:** Spins up an Azure SQL Server and an Azure SQL Database (`Basic` tier in `swedencentral`) only for the ~3-minute duration of a validation run (~£0.01 per run).
* **Dynamic Network Isolation:** Detects the GitHub Actions runner's ephemeral public IPv4 address at runtime and provisions a single-IP firewall rule (`AllowGitHubRunner`), avoiding broad `0.0.0.0` rules.
* **Automated Schema & Integrity Testing:** Executes `database/validate_db.ps1` with retry logic to deploy schema changes and verify database integrity.
* **Guaranteed Teardown (`if: always()`):** Runs `terraform destroy` unconditionally—even if schema validation fails—ensuring zero orphaned resources and no ongoing cloud spend.

## Pipeline Workflow

1. **Trigger:** Runs automatically on Pull Requests modifying `database/**` or `infra/**`, or manually via `workflow_dispatch` (with an optional `simulate_failure` toggle to verify teardown resilience).
2. **Provision:** Terraform deploys the Resource Group, Azure SQL Server, Basic SQL Database, and runner-specific firewall rule (6 resources total).
3. **Validate:** PowerShell connects to the endpoint, applies SQL migrations, and runs integrity assertions.
4. **Teardown:** Terraform destroys all 6 resources regardless of previous step outcomes.

## Repository Structure

```text
├── .github/workflows/
│   └── release-pipeline.yml   # GitHub Actions CI/CD workflow with guaranteed teardown
├── database/
│   └── validate_db.ps1        # PowerShell deployment & schema integrity validation script
└── infra/
    ├── main.tf                # Azure SQL Server, Basic DB, and dynamic firewall rule
    ├── variables.tf           # Input variables including ephemeral runner_ip
    └── outputs.tf             # Server FQDN, database name, and admin login outputs
