SET NOCOUNT ON;
SET XACT_ABORT ON;

-- 1. Таблица журнала релизов
CREATE TABLE dbo.ReleaseHistory (
    ReleaseId        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ReleaseHistory PRIMARY KEY,
    VersionTag       NVARCHAR(50)      NOT NULL CONSTRAINT UQ_ReleaseHistory_VersionTag UNIQUE,
    ComponentName    NVARCHAR(100)     NOT NULL,
    DeployedAtUtc    DATETIME2(0)      NOT NULL CONSTRAINT DF_ReleaseHistory_DeployedAtUtc DEFAULT SYSUTCDATETIME(),
    ValidationStatus NVARCHAR(20)      NOT NULL CONSTRAINT CK_ReleaseHistory_Status CHECK (ValidationStatus IN ('PENDING', 'VERIFIED', 'ROLLED_BACK'))
);

-- 2. Таблица критических параметров конфигурации
CREATE TABLE dbo.SystemParameters (
    ParamKey   NVARCHAR(100) NOT NULL CONSTRAINT PK_SystemParameters PRIMARY KEY,
    ParamValue NVARCHAR(255) NOT NULL,
    IsCritical BIT           NOT NULL CONSTRAINT DF_SystemParameters_IsCritical DEFAULT (1),
    UpdatedBy  NVARCHAR(100) NOT NULL
);

-- 3. Наполнение контрольными (эталонными) данными
INSERT INTO dbo.ReleaseHistory (VersionTag, ComponentName, ValidationStatus)
VALUES
    ('v1.0.0-baseline', 'CoreDatabase', 'VERIFIED'),
    ('v1.1.0-rc1',      'CoreDatabase', 'PENDING');

INSERT INTO dbo.SystemParameters (ParamKey, ParamValue, IsCritical, UpdatedBy)
VALUES
    ('DB_SCHEMA_VERSION',     '1.1.0', 1, 'ReleasePipeline'),
    ('AUDIT_LOGGING_ENABLED', 'TRUE',  1, 'ReleasePipeline'),
    ('MAX_RETRY_THRESHOLD',   '3',     1, 'ReleasePipeline');
GO

-- 4. Представление для быстрой сводки состояния релиза
CREATE VIEW dbo.vw_ReleaseValidationSummary AS
SELECT
    r.VersionTag,
    r.ComponentName,
    r.ValidationStatus,
    p.ParamValue AS ActiveSchemaVersion
FROM dbo.ReleaseHistory r
CROSS JOIN dbo.SystemParameters p
WHERE p.ParamKey = 'DB_SCHEMA_VERSION';
GO
