# FHIR Healthcare Analytics — Metadata-Driven Incremental Databricks Project

This version removes workflow date parameters (`RUN_DATE`, `START_DATE`, `END_DATE`, widgets) and uses persistent metadata tables as the control plane.

## Incremental control flow

```text
HAPI FHIR API
    |
    v
RAW JSON + ingestion_date
    |
    +--> raw.ingestion_audit (retained)
    +--> raw.raw_metadata
    |
    v
BRONZE Delta, partitioned by ingestion_date
    |
    +--> bronze.bronze_metadata
    |
    v
SILVER Delta, partitioned by ingestion_date
    |
    +--> silver.silver_metadata
    |
    v
GOLD SCD2 + reporting tables
    |
    +--> gold.gold_metadata
```

## Initial and subsequent execution

**First execution:** if the resource has no successful raw metadata yet, ingestion loads exactly:
- 2026-08-23
- 2026-08-24
- 2026-08-25

**Every later execution:** each resource finds its latest successful raw ingestion date and processes missing calendar dates through the current Asia/Kolkata date. Therefore, after an initial load through 2026-08-25 in the assessment example, the next run processes 2026-08-26. Re-running on 2026-08-26 sees a SUCCESS metadata row and skips it.

The same metadata gate is applied independently at Bronze, Silver and Gold.

## Metadata tables

| Layer | Table | Purpose |
|---|---|---|
| Raw | `fhir_analytics.raw.raw_metadata` | Controls API/file ingestion by resource + ingestion_date |
| Raw | `fhir_analytics.raw.ingestion_audit` | Existing page/file-level audit retained |
| Bronze | `fhir_analytics.bronze.bronze_metadata` | Controls Raw -> Bronze partitions |
| Silver | `fhir_analytics.silver.silver_metadata` | Controls Bronze -> Silver partitions |
| Gold | `fhir_analytics.gold.gold_metadata` | Controls Silver -> Gold/SCD2 partitions |

Metadata records include resource, ingestion date, layer, source/target, path/table, status, row/page counts, extraction timestamp, start/end timestamps, creation time and error message.

## Idempotency

A partition is processed only when:
1. The upstream layer has a `SUCCESS` metadata record.
2. The current layer does not have a `SUCCESS` record for the same resource + ingestion_date.

Failures are logged as `FAILED` and are not treated as complete, so the next workflow run retries them.

## FHIR pagination

The Raw notebooks call the HAPI FHIR R4 API using `_count` and `_lastUpdated`, preserve each original Bundle as JSON, and follow the Bundle `next` link until pagination ends.

## SCD Type 2

Gold retains the supplied SCD2 design:
- `record_hash`
- `effective_start`
- `effective_end`
- `is_current`
- `created_at`
- `updated_at`

Business keys:
- Patient: `patient_id`
- Encounter: `encounter_id`
- Observation: `observation_id`
- Condition: `condition_id`

## Databricks Workflow

The workflow contains no parameters:

Patient ingestion -> Encounter ingestion -> Observation ingestion -> Condition ingestion -> Bronze -> Silver -> Gold.

Replace the placeholder notebook paths/cluster settings in `databricks/workflows/fhir_metadata_incremental_job.json` when importing the job.

## Important implementation note

The ingestion date is a data partition/control key, not a workflow parameter. It is discovered from metadata and the current calendar date. No user-supplied run date is required.
