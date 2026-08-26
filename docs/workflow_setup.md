# Databricks Workflow Orchestration Setup

## 1. Overview

The FHIR Healthcare Analytics project uses a Databricks Workflow Job to orchestrate the complete Medallion Lakehouse pipeline.

The workflow processes FHIR resources in this order:

```text
Patient Ingestion
       ↓
Encounter Ingestion
       ↓
Observation Ingestion
       ↓
Condition Ingestion
       ↓
Bronze Processing
       ↓
Silver Processing
       ↓
Gold Processing
```

The workflow is designed to run **without Job parameters**. The notebooks determine what needs to be processed by checking the metadata tables.

---

## 2. Workflow Tasks

| Order | Task | Purpose |
|---:|---|---|
| 1 | `patient_ingestion` | Incrementally ingest Patient API data into Raw |
| 2 | `encounter_ingestion` | Incrementally ingest Encounter API data into Raw |
| 3 | `observation_ingestion` | Incrementally ingest Observation API data into Raw |
| 4 | `condition_ingestion` | Incrementally ingest Condition API data into Raw |
| 5 | `bronze_processing` | Convert new Raw JSON data into Bronze Delta tables |
| 6 | `silver_processing` | Clean, transform and deduplicate Bronze data |
| 7 | `gold_processing` | Build SCD Type 2 and analytical Gold tables |

---

## 3. Create the Databricks Job

In Databricks:

1. Open **Jobs & Pipelines**.
2. Select **Create**.
3. Select **Job**.
4. Use the Job name:

```text
FHIR Healthcare Analytics - Daily Pipeline
```

---

## 4. Configure Task Dependencies

Create the seven notebook tasks with the following dependencies.

### Patient

```text
Task name:
patient_ingestion

Notebook:
01_patient_ingestion

Depends on:
None
```

### Encounter

```text
Task name:
encounter_ingestion

Notebook:
02_encounter_ingestion

Depends on:
patient_ingestion
```

### Observation

```text
Task name:
observation_ingestion

Notebook:
03_observation_ingestion

Depends on:
encounter_ingestion
```

### Condition

```text
Task name:
condition_ingestion

Notebook:
04_condition_ingestion

Depends on:
observation_ingestion
```

### Bronze

```text
Task name:
bronze_processing

Notebook:
05_bronze

Depends on:
condition_ingestion
```

### Silver

```text
Task name:
silver_processing

Notebook:
06_silver

Depends on:
bronze_processing
```

### Gold

```text
Task name:
gold_processing

Notebook:
07_gold

Depends on:
silver_processing
```

---

## 5. Final Workflow DAG

```text
┌───────────────────────┐
│ Patient Ingestion     │
└───────────┬───────────┘
            ↓
┌───────────────────────┐
│ Encounter Ingestion   │
└───────────┬───────────┘
            ↓
┌───────────────────────┐
│ Observation Ingestion │
└───────────┬───────────┘
            ↓
┌───────────────────────┐
│ Condition Ingestion   │
└───────────┬───────────┘
            ↓
┌───────────────────────┐
│ Bronze Processing     │
└───────────┬───────────┘
            ↓
┌───────────────────────┐
│ Silver Processing     │
└───────────┬───────────┘
            ↓
┌───────────────────────┐
│ Gold Processing       │
└───────────────────────┘
```

![FHIR Databricks Workflow DAG](/docs/images/final_job_image.png)
---

## 6. Initial Load

For the initial project demonstration, the ingestion notebooks process:

```text
2026-08-23
2026-08-24
2026-08-25
```

The successful processing status is stored in the corresponding metadata tables.

After the initial load, the workflow does not require a manually supplied date.

---

## 7. Subsequent Daily Runs

The Job can be scheduled to run daily.

The schedule controls **when the Job starts**.

It does not specify which date to process.

The notebooks discover pending data from metadata.

For example, if a new ingestion date is available:

```text
2026-08-26
```

and it has not been successfully processed, it becomes pending work.

The flow is:

```text
New Raw data
      ↓
Bronze
      ↓
Silver
      ↓
Gold
```

The following run can process the next unprocessed date in exactly the same way.

---

## 8. Rerun Behavior

If the Job is rerun after successful processing, previously successful dates are skipped.

Example:

```text
Raw SUCCESS:
2026-08-23
2026-08-24
2026-08-25

Bronze SUCCESS:
2026-08-23
2026-08-24
2026-08-25
```

Then:

```text
Bronze pending dates:
[]
```

The same principle applies to Silver and Gold.

This prevents unnecessary duplicate processing.

---

## 9. Failure and Retry Behavior

If a layer fails for an ingestion date, that date is not considered successfully processed.

Example:

```text
Bronze
2026-08-26
FAILED
```

Because the date is not marked `SUCCESS`, a later workflow execution can identify it as pending and retry it.

After successful processing:

```text
Bronze
2026-08-26
SUCCESS
```

The date is then skipped on subsequent reruns.

---

## 10. Metadata Tables

### Raw

```text
fhir_analytics.raw.raw_metadata
```

Tracks API ingestion.

### Bronze

```text
fhir_analytics.bronze.bronze_metadata
```

Tracks Raw → Bronze processing.

### Silver

```text
fhir_analytics.silver.silver_metadata
```

Tracks Bronze → Silver processing.

### Gold

```text
fhir_analytics.gold.gold_metadata
```

Tracks Silver → Gold processing.

Typical metadata fields include:

```text
resource_name
ingestion_date
layer
source_name
target_name
target_path
status
record_count
page_count
extraction_timestamp
start_timestamp
end_timestamp
created_at
error_message
```

---

## 11. Required Unity Catalog Objects

Catalog:

```text
fhir_analytics
```

Schemas:

```text
fhir_analytics.raw
fhir_analytics.bronze
fhir_analytics.silver
fhir_analytics.gold
```

Raw Volume:

```text
/Volumes/fhir_analytics/raw/fhir_raw_files
```

The Databricks execution identity must have the required permissions to read/write the Volume, use the schemas, and read/write the Delta tables.

---

## 12. Schedule Configuration

After all seven tasks are configured, configure the Job schedule.

Recommended:

```text
Schedule:
Daily
```

Select the required execution time.

The schedule only determines when the workflow starts. Metadata determines what data is processed.

---

## 13. Validation

Perform a manual Job Run and verify:

```text
✓ Patient Ingestion
✓ Encounter Ingestion
✓ Observation Ingestion
✓ Condition Ingestion
✓ Bronze Processing
✓ Silver Processing
✓ Gold Processing
```

Then verify:

```sql
SELECT *
FROM fhir_analytics.raw.raw_metadata
ORDER BY created_at DESC;
```

```sql
SELECT *
FROM fhir_analytics.bronze.bronze_metadata
ORDER BY created_at DESC;
```

```sql
SELECT *
FROM fhir_analytics.silver.silver_metadata
ORDER BY created_at DESC;
```

```sql
SELECT *
FROM fhir_analytics.gold.gold_metadata
ORDER BY created_at DESC;
```

Successfully processed dates should have:

```text
status = SUCCESS
```

---

## 15. Incremental Processing Validation

Run the Job again after a successful initial run.

Previously successful dates should not be processed again.

Expected output can be:

```text
patient pending dates: []
encounter pending dates: []
observation pending dates: []
condition pending dates: []
```

If a new ingestion date exists, only that date should appear as pending.

Example:

```text
patient pending dates: ['2026-08-26']
```

This confirms that incremental processing is controlled by metadata rather than Job parameters.

---

## 15. Final Architecture

```text
                    Databricks Job
                          │
                    No Parameters
                          │
                          ▼
              ┌─────────────────────┐
              │ Patient Ingestion   │
              └──────────┬──────────┘
                         ↓
              ┌─────────────────────┐
              │ Encounter Ingestion │
              └──────────┬──────────┘
                         ↓
              ┌─────────────────────┐
              │ Observation         │
              │ Ingestion           │
              └──────────┬──────────┘
                         ↓
              ┌─────────────────────┐
              │ Condition Ingestion │
              └──────────┬──────────┘
                         ↓
                     RAW JSON
                         │
                  raw_metadata
                         │
                         ▼
                      BRONZE
                         │
                bronze_metadata
                         │
                         ▼
                      SILVER
                         │
                silver_metadata
                         │
                         ▼
                       GOLD
                         │
                 gold_metadata
                         │
                         ▼
                     Power BI
```

## 16. Key Design Decision

The Databricks Workflow is responsible for **orchestration**.

The metadata tables are responsible for **incremental state management**.

Therefore:

```text
Databricks Job
     ↓
Starts notebooks
     ↓
Metadata determines pending work
     ↓
Only unprocessed ingestion dates are processed
```

