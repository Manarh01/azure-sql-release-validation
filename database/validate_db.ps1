param(
    [Parameter(Mandatory = $true)]
    [string]$ServerFqdn,

    [Parameter(Mandatory = $true)]
    [string]$DatabaseName,

    [Parameter(Mandatory = $true)]
    [string]$Username,

    [Parameter(Mandatory = $true)]
    [string]$Password,

    [Parameter(Mandatory = $false)]
    [string]$SchemaFilePath = "$PSScriptRoot/init_schema.sql"
)

$ErrorActionPreference = "Stop"

Import-Module SqlServer

$connectionParams = @{
    ServerInstance = $ServerFqdn
    Database       = $DatabaseName
    Username       = $Username
    Password       = $Password
    Encrypt        = "Mandatory"
    QueryTimeout   = 30
}

Write-Host "=== STARTING AZURE SQL RELEASE VALIDATION ===" -ForegroundColor Cyan
Write-Host "[INFO] Target Server: $ServerFqdn | Database: $DatabaseName"

try {
    # 1. Накат схемы с повторными попытками (на случай «пробуждения» Serverless БД)
    $maxRetries = 3
    $deployed = $false
    for ($attempt = 1; $attempt -le $maxRetries; $attempt++) {
        try {
            Write-Host "[INFO] Applying schema script (Attempt $attempt of $maxRetries)..."
            Invoke-Sqlcmd @connectionParams -InputFile $SchemaFilePath
            $deployed = $true
            break
        }
        catch {
            if ($attempt -eq $maxRetries) { throw }
            Write-Warning "Database warming up. Retrying in 10 seconds..."
            Start-Sleep -Seconds 10
        }
    }

    if ($deployed) {
        Write-Host "[PASS] Schema and seed data deployed successfully." -ForegroundColor Green
    }

    # 2. Проверка наличия таблиц и представления в системном каталоге
    $objectsQuery = @"
SELECT COUNT(*) AS ObjCount
FROM sys.objects
WHERE name IN ('ReleaseHistory', 'SystemParameters', 'vw_ReleaseValidationSummary')
  AND type IN ('U', 'V');
"@
    $objResult = Invoke-Sqlcmd @connectionParams -Query $objectsQuery
    if ($objResult.ObjCount -ne 3) {
        throw "Schema validation failed: expected 3 objects, found $($objResult.ObjCount)."
    }
    Write-Host "[PASS] All required tables and views exist (3/3)." -ForegroundColor Green

    # 3. Проверка эталонной версии схемы
    $versionQuery = "SELECT ParamValue FROM dbo.SystemParameters WHERE ParamKey = 'DB_SCHEMA_VERSION';"
    $versionResult = Invoke-Sqlcmd @connectionParams -Query $versionQuery
    if ($versionResult.ParamValue -ne "1.1.0") {
        throw "Version mismatch: expected '1.1.0', found '$($versionResult.ParamValue)'."
    }
    Write-Host "[PASS] Active DB_SCHEMA_VERSION verified: $($versionResult.ParamValue)." -ForegroundColor Green

    # 4. Негативный QA-тест: проверка, что CHECK constraint блокирует невалидный статус
    $negativeTestQuery = @"
BEGIN TRY
    INSERT INTO dbo.ReleaseHistory (VersionTag, ComponentName, ValidationStatus)
    VALUES ('v9.9.9-bad', 'CoreDatabase', 'CORRUPTED_STATUS');
    SELECT 0 AS ConstraintBlocked;
END TRY
BEGIN CATCH
    SELECT 1 AS ConstraintBlocked;
END CATCH
"@
    $constraintResult = Invoke-Sqlcmd @connectionParams -Query $negativeTestQuery
    if ($constraintResult.ConstraintBlocked -ne 1) {
        throw "Integrity failure: CHECK constraint CK_ReleaseHistory_Status did not block invalid data!"
    }
    Write-Host "[PASS] Negative test passed: CHECK constraint rejected invalid status." -ForegroundColor Green

    # 5. Перевод релиза в статус VERIFIED и финальная проверка через View
    $promoteQuery = @"
UPDATE dbo.ReleaseHistory
SET ValidationStatus = 'VERIFIED'
WHERE VersionTag = 'v1.1.0-rc1';

SELECT COUNT(*) AS PendingCount
FROM dbo.vw_ReleaseValidationSummary
WHERE ValidationStatus <> 'VERIFIED';
"@
    $promoteResult = Invoke-Sqlcmd @connectionParams -Query $promoteQuery
    if ($promoteResult.PendingCount -ne 0) {
        throw "Release gate failed: $($promoteResult.PendingCount) unverified records remain."
    }
    Write-Host "[PASS] Release v1.1.0-rc1 promoted and verified across summary view." -ForegroundColor Green

    Write-Host "=== ALL VALIDATION GATES PASSED (EXIT 0) ===" -ForegroundColor Cyan
    exit 0
}
catch {
    Write-Host "[FAIL] Validation pipeline aborted: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
