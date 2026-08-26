# Databricks Environment & Project Setup

## 1. Purpose

Before running the FHIR ingestion, Bronze, Silver, or Gold notebooks, prepare the Databricks Unity Catalog environment.

Project structure:

```text
fhir_analytics
├── raw
├── bronze
├── silver
└── gold
```

---

## 2. Create the Catalog

Run in a Databricks SQL editor or supported notebook:

```sql
CREATE CATALOG IF NOT EXISTS fhir_analytics;
```

Verify:

```sql
SHOW CATALOGS;
```

---

## 3. Create the Medallion Schemas

```sql
CREATE SCHEMA IF NOT EXISTS fhir_analytics.raw;
CREATE SCHEMA IF NOT EXISTS fhir_analytics.bronze;
CREATE SCHEMA IF NOT EXISTS fhir_analytics.silver;
CREATE SCHEMA IF NOT EXISTS fhir_analytics.gold;
```

Verify:

```sql
SHOW SCHEMAS IN fhir_analytics;
```

Expected:

```text
raw
bronze
silver
gold
```

---

## 4. Create the Raw Volume

The Raw layer stores the original FHIR API JSON responses.

```sql
CREATE VOLUME IF NOT EXISTS fhir_analytics.raw.fhir_raw_files;
```

Physical path:

```text
/Volumes/fhir_analytics/raw/fhir_raw_files
```

Expected structure:

```text
/Volumes/fhir_analytics/raw/fhir_raw_files/
├── patient/
├── encounter/
├── observation/
└── condition/
```

Each resource is partitioned by ingestion date:

```text
patient/ingestion_date=2026-08-23/
patient/ingestion_date=2026-08-24/
patient/ingestion_date=2026-08-25/
```

---

## 5. Create the Bronze Volume

The project uses the Bronze Volume for the Bronze physical data location.

```sql
CREATE VOLUME IF NOT EXISTS fhir_analytics.bronze.fhir_bronze_files;
```

Physical path:

```text
/Volumes/fhir_analytics/bronze/fhir_bronze_files
```

Expected resource locations:

```text
/Volumes/fhir_analytics/bronze/fhir_bronze_files/patient
/Volumes/fhir_analytics/bronze/fhir_bronze_files/encounter
/Volumes/fhir_analytics/bronze/fhir_bronze_files/observation
/Volumes/fhir_analytics/bronze/fhir_bronze_files/condition
```

The exact table/path relationship must match the Bronze notebook implementation. If a resource is registered as a Delta table, downstream Silver processing should read that table rather than assuming a Volume path.

---

## 6. Metadata Tables

The project uses metadata-driven incremental processing.

### Raw

```text
fhir_analytics.raw.raw_metadata
fhir_analytics.raw.ingestion_audit
```

`raw_metadata` tracks whether API data has successfully reached Raw.

The existing `ingestion_audit` table is retained for detailed API/page-level audit information.

### Bronze

```text
fhir_analytics.bronze.bronze_metadata
```

Tracks:

```text
Raw → Bronze
```

### Silver

```text
fhir_analytics.silver.silver_metadata
```

Tracks:

```text
Bronze → Silver
```

### Gold

```text
fhir_analytics.gold.gold_metadata
```

Tracks:

```text
Silver → Gold
```

---

## 7. Metadata-Driven Incremental Processing

The workflow does not use date parameters.

Do not configure:

```text
RUN_DATE
START_DATE
END_DATE
RUN_TIME
```

Each layer checks its source metadata and target metadata.

Example:

```text
Raw SUCCESS
2026-08-23
2026-08-24
2026-08-25
2026-08-26

        MINUS

Bronze SUCCESS
2026-08-23
2026-08-24
2026-08-25

        =

Bronze pending
2026-08-26
```

Only the pending ingestion date is processed.

The same pattern is used for:

```text
Raw → Bronze
Bronze → Silver
Silver → Gold
```

---

## 8. Initial Load

For the initial project demonstration, process:

```text
2026-08-23
2026-08-24
2026-08-25
```

After successful processing, the dates are stored in the corresponding metadata tables.

A rerun must skip dates already marked `SUCCESS`.

---

## 9. Subsequent Runs

After the initial load, no workflow date parameter is required.

When new source data is available, the ingestion process identifies the new work and records it in Raw metadata.

Downstream layers compare metadata and process only dates that are not already marked `SUCCESS`.

Example:

```text
Raw:
23 SUCCESS
24 SUCCESS
25 SUCCESS
26 SUCCESS

Bronze:
23 SUCCESS
24 SUCCESS
25 SUCCESS

Bronze pending:
26
```

---

## 10. Required Permissions

The Databricks Job identity must have appropriate Unity Catalog permissions to:

- Use the `fhir_analytics` catalog.
- Use the `raw`, `bronze`, `silver`, and `gold` schemas.
- Read/write the required Volumes.
- Read/write the required Delta tables.
- Insert and read metadata records.

Example grants for an administrator to adapt to the actual workflow principal:

```sql
GRANT USE CATALOG ON CATALOG fhir_analytics TO `<principal>`;

GRANT USE SCHEMA ON SCHEMA fhir_analytics.raw TO `<principal>`;
GRANT USE SCHEMA ON SCHEMA fhir_analytics.bronze TO `<principal>`;
GRANT USE SCHEMA ON SCHEMA fhir_analytics.silver TO `<principal>`;
GRANT USE SCHEMA ON SCHEMA fhir_analytics.gold TO `<principal>`;
```

Additional table/Volume privileges should be granted according to the organization's security model.

---

## 11. Validate the Environment

Check the catalog:

```sql
SELECT current_catalog();
```

Check schemas:

```sql
SHOW SCHEMAS IN fhir_analytics;
```

Check Raw Volume:

```sql
SHOW VOLUMES IN fhir_analytics.raw;
```

Check Bronze Volume:

```sql
SHOW VOLUMES IN fhir_analytics.bronze;
```

Expected Volumes:

```text
fhir_analytics.raw.fhir_raw_files
fhir_analytics.bronze.fhir_bronze_files
```

---

## 12. Project Setup Order

Follow this order:

```text
Databricks Workspace
        ↓
Unity Catalog
        ↓
Create fhir_analytics Catalog
        ↓
Create raw Schema
        ↓
Create bronze Schema
        ↓
Create silver Schema
        ↓
Create gold Schema
        ↓
Create Raw Volume
        ↓
Create Bronze Volume
        ↓
Configure permissions
        ↓
Import Git repository / notebooks
        ↓
Run initial ingestion
        ↓
Verify Raw metadata
        ↓
Run Bronze
        ↓
Run Silver
        ↓
Run Gold
        ↓
Configure Databricks Workflow
        ↓
Schedule Job
```

---

## 13. Final Architecture

```text
                    Databricks
                        │
                        ▼
              fhir_analytics Catalog
                        │
       ┌────────────────┼────────────────┐
       ▼                ▼                ▼
      RAW             BRONZE           SILVER
       │                │                │
   Raw JSON        Delta/structured   Cleaned data
       │                │                │
raw_metadata    bronze_metadata   silver_metadata
       │                │                │
       └────────────────┼────────────────┘
                        ▼
                       GOLD
                        │
                 gold_metadata
                        │
                        ▼
                  Power BI
```

---

## 14. Important Rule

The Databricks environment must be prepared before running the project workflow.

The notebooks may contain defensive `CREATE SCHEMA IF NOT EXISTS` statements, but the catalog, schemas, Volumes, and permissions should be verified first.

The architecture is:

```text
Environment Setup
       ↓
Raw API Ingestion
       ↓
Raw Metadata
       ↓
Bronze
       ↓
Bronze Metadata
       ↓
Silver
       ↓
Silver Metadata
       ↓
Gold
       ↓
Gold Metadata
       ↓
Power BI
```

The workflow itself requires **no `RUN_DATE`, `START_DATE`, or `END_DATE` parameters**.
