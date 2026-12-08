# Automated Azure SQL Release Validation Pipeline

[![Azure SQL Release Validation Pipeline](https://github.com/Manarh01/azure-sql-release-validation/actions/workflows/release-pipeline.yml/badge.svg)](https://github.com/Manarh01/azure-sql-release-validation/actions/workflows/release-pipeline.yml)

An end-to-end **Infrastructure-as-Code (IaC)** and **Automated Database Release Gate** solution built with **Terraform**, **PowerShell**, **T-SQL**, and **GitHub Actions**. 

Designed around Enterprise Release Management and QA best practices, this pipeline provisions an ephemeral Azure SQL environment on demand, executes schema deployment and data integrity assertions, and guarantees zero-cost resource teardown regardless of test outcomes.

---

## Architecture & Pipeline Workflow

Triggered manually via `workflow_dispatch`, the GitHub Actions runner executes three sequential stages:

1. **Stage 1 — Ephemeral Provisioning (`Terraform`)**
   * Deploys an isolated Resource Group, Azure SQL Server, firewall rules, and a Serverless Azure SQL Database in `swedencentral`.
   * Dynamically exports the generated server FQDN and database metadata into the CI/CD runtime environment.
2. **Stage 2 — Release Deployment & Quality Gate (`PowerShell` + `T-SQL`)**
   * Connects over encrypted TLS using the `SqlServer` PowerShell module with built-in retry logic to handle serverless cold-start warm-up.
   * Applies `init_schema.sql` (tables, constraints, views, and baseline seed data).
   * Executes automated QA assertions in `validate_db.ps1`:
     * Verifies schema object existence in `sys.objects`.
     * Validates active schema version parameters.
     * Runs a **negative integrity test** confirming `CHECK` constraints reject corrupted release statuses.
     * Promotes the release candidate to `VERIFIED` and validates final state via reporting views, returning strict exit codes (`0` or `1`).
3. **Stage 3 — Guaranteed Teardown (`if: always()`)**
   * Executes `terraform destroy -auto-approve` unconditionally—even if database validation fails—eliminating cloud drift and idle costs.

---

## Repository Structure

```text
azure-sql-release-validation/
├── .github/workflows/
│   └── release-pipeline.yml   # CI/CD orchestration (Provision -> Validate -> Destroy)
├── infra/
│   ├── providers.tf           # AzureRM & Random provider configuration
│   ├── variables.tf           # Environment & region parameters (swedencentral)
│   ├── main.tf                # Azure SQL Server, Firewall & Serverless DB definition
│   └── outputs.tf             # Runtime connection outputs for downstream scripts
├── database/
│   ├── init_schema.sql        # Relational schema, constraints, views & seed data
│   └── validate_db.ps1        # PowerShell automated release gate & negative tests
└── README.md
