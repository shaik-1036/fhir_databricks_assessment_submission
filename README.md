# FHIR Analytics — Databricks Assessment

## Project Overview

This project implements an end-to-end **FHIR Healthcare Analytics Data Engineering platform** using **Databricks** and a **Medallion Lakehouse Architecture**.

FHIR data is extracted from the public HAPI FHIR R4 API and processed through:

```text
HAPI FHIR R4 API
        ↓
      RAW
        ↓
     BRONZE
        ↓
     SILVER
        ↓
      GOLD
```

The four FHIR resources processed are:

- Patient
- Encounter
- Observation
- Condition

The project uses **metadata-driven incremental processing** across all four layers.

---

# 1. Architecture

```text
                    HAPI FHIR R4 API
                           │
                           ▼
                    ┌─────────────┐
                    │  Raw JSON   │
                    └──────┬──────┘
                           │
                    raw_metadata
                           │
                           ▼
                    ┌─────────────┐
                    │   Bronze    │
                    │ Delta Tables│
                    │  in Volumes │
                    └──────┬──────┘
                           │
                   bronze_metadata
                           │
                           ▼
                    ┌─────────────┐
                    │   Silver    │
                    │ Delta Tables│
                    │  in Volumes │
                    └──────┬──────┘
                           │
                   silver_metadata
                           │
                           ▼
                    ┌─────────────┐
                    │    Gold     │
                    │ Delta Tables│
                    │  in Volumes │
                    └──────┬──────┘
                           │
                    gold_metadata
```

---

# 2. FHIR Resources

The project ingests:

| Resource | Purpose |
|---|---|
| Patient | Patient demographic and status information |
| Encounter | Healthcare encounter/activity information |
| Observation | Clinical observations and measurements |
| Condition | Patient medical conditions |

Required ingestion order:

```text
Patient
   ↓
Encounter
   ↓
Observation
   ↓
Condition
```

---

# 3. Repository Structure

The repository is organized as follows:

```text
fhir-healthcare-analytics/
│
├── databricks/
│   └── workflows/
│
├── docs/
│   ├── images/
│   │   └── final_job_image.png
│   ├── architecture.md
│   ├── data_dictionary.md
│   ├── databricks_environment_setup.md
│   ├── metadata_control.md
│   ├── scd_type_2.md
│   ├── validation.md
│   └── workflow_setup.md
│
├── notebooks/
│   ├── 01_ingestion/
│   ├── 02_bronze/
│   ├── 03_silver/
│   └── 04_gold/
│
├── sql/
│
├── .gitignore
├── LICENSE
└── README.md
```

The project does **not** include a Power BI folder in the repository structure.

---

# 4. Databricks Environment

The project uses Unity Catalog with:

```text
Catalog:
fhir_analytics
```

Schemas:

```text
fhir_analytics.raw
fhir_analytics.bronze
fhir_analytics.silver
fhir_analytics.gold
```

The required environment setup is documented in:

```text
docs/databricks_environment_setup.md
```

---

# 5. Volume Storage

All project layer data is stored in Databricks Volumes.

## Raw

```text
/Volumes/fhir_analytics/raw/fhir_raw_files
```

Raw JSON responses are stored by resource and ingestion date.

Example:

```text
/Volumes/fhir_analytics/raw/fhir_raw_files/
├── patient/
│   └── ingestion_date=2026-08-23/
├── encounter/
│   └── ingestion_date=2026-08-23/
├── observation/
│   └── ingestion_date=2026-08-23/
└── condition/
    └── ingestion_date=2026-08-23/
```

## Bronze

Bronze Delta data is stored in the Bronze Volume:

```text
/Volumes/fhir_analytics/bronze/fhir_bronze_files
```

Example:

```text
/Volumes/fhir_analytics/bronze/fhir_bronze_files/
├── patient/
├── encounter/
├── observation/
└── condition/
```

The Bronze layer is stored in Volumes and is represented as Delta data.

The Bronze resources are:

```text
patient
encounter
observation
condition
```

Bronze metadata is maintained in:

```text
fhir_analytics.bronze.bronze_metadata
```

Bronze reads only Raw dates that have successfully completed Raw ingestion and have not yet been successfully processed by Bronze.

---

# 6. Raw Layer

The Raw layer preserves the original FHIR API JSON responses.

Data is stored by:

```text
resource
+
ingestion_date
```

Example:

```text
raw/
├── patient/
│   ├── ingestion_date=2026-08-23/
│   ├── ingestion_date=2026-08-24/
│   └── ingestion_date=2026-08-25/
│
├── encounter/
├── observation/
└── condition/
```

Raw metadata:

```text
fhir_analytics.raw.raw_metadata
```

The existing ingestion audit table is retained:

```text
fhir_analytics.raw.ingestion_audit
```

The Raw layer records information such as:

- Resource name
- Ingestion date
- API URL
- API parameters
- Page number
- File path
- Record count
- Extraction timestamp
- Load timestamp
- Status
- Error information

---

# 7. Bronze Layer

Bronze converts Raw FHIR JSON responses into structured Delta data.

Bronze data is stored in the Volume path:

```text
/Volumes/fhir_analytics/bronze/fhir_bronze_files
```

Resources:

```text
patient
encounter
observation
condition
```

Bronze metadata:

```text
fhir_analytics.bronze.bronze_metadata
```

Bronze processing is metadata-driven.

For every resource:

```text
Raw metadata SUCCESS
        +
Bronze metadata NOT SUCCESS
        ↓
      Process
```

If the date has already been successfully processed in Bronze:

```text
Bronze metadata = SUCCESS
        ↓
      SKIP
```

Bronze processes only pending ingestion dates.

---

# 8. Silver Layer

Silver reads the structured Bronze Delta data and performs resource-specific transformations.

Silver resources:

```text
patient
encounter
observation
condition
```

Silver data is stored in the Silver layer/Volume according to the project configuration.

Silver processing includes:

- Data cleaning
- NULL handling
- Business columns
- Deduplication
- Latest-record selection
- Resource-specific transformations

Silver metadata:

```text
fhir_analytics.silver.silver_metadata
```

Incremental processing:

```text
Bronze SUCCESS
        +
Silver NOT SUCCESS
        ↓
Process only pending ingestion_date
```

Already processed dates are skipped.

---

# 9. Gold Layer

Gold reads only the pending ingestion dates from Silver.

Gold contains analytical and historical data structures, including:

```text
patient_scd2
encounter_scd2
observation_scd2
condition_scd2
```

Analytical tables include:

```text
dim_patient
fact_encounter
fact_observation
fact_condition
daily_healthcare_summary
```

Gold metadata:

```text
fhir_analytics.gold.gold_metadata
```

Gold processing:

```text
Silver SUCCESS
        +
Gold NOT SUCCESS
        ↓
Process pending ingestion_date
```

If the ingestion date has already been processed successfully, Gold skips it.

---

# 10. Metadata-Driven Incremental Processing

The project intentionally does **not** use:

```text
RUN_DATE
START_DATE
END_DATE
RUN_TIME
```

The pipeline determines work using metadata tables.

The general rule is:

```text
Source Layer SUCCESS
        -
Target Layer SUCCESS
        =
Pending Dates
```

For example:

```text
RAW SUCCESS
23
24
25
26

BRONZE SUCCESS
23
24
25

BRONZE PENDING
26
```

Only `26` is processed.

The same approach is used for:

```text
RAW → BRONZE
BRONZE → SILVER
SILVER → GOLD
```

This prevents unnecessary reprocessing and duplicate data during workflow reruns.

Detailed metadata documentation:

```text
docs/metadata_control.md
```

---

# 11. Initial Load

For the initial project demonstration, the pipeline processes:

```text
2026-08-23
2026-08-24
2026-08-25
```

After successful processing, each layer records the processed ingestion date in its metadata table.

Subsequent executions determine pending work from the metadata tables instead of receiving a date parameter.

---

# 12. Databricks Workflow Orchestration

The Databricks Job follows this dependency order:

```text
Patient Ingestion
        ↓
Encounter Ingestion
        ↓
Observation Ingestion
        ↓
Condition Ingestion
        ↓
Bronze
        ↓
Silver
        ↓
Gold
```

The workflow does not require date parameters.

Workflow documentation:

```text
docs/workflow_setup.md
```

Workflow image:

![Final Databricks Workflow](docs/images/final_job_image.png)

---

# 13. SCD Type 2

The Gold layer supports historical version tracking using SCD Type 2.

SCD2 records include fields such as:

```text
record_hash
effective_start
effective_end
is_current
```

This allows historical versions of FHIR records to be maintained.

Detailed documentation:

```text
docs/scd_type_2.md
```

---

# 14. Validation

Pipeline validation includes:

- Raw ingestion validation
- Raw metadata validation
- Bronze data validation
- Bronze metadata validation
- Silver transformation validation
- Silver metadata validation
- Gold validation
- Gold metadata validation
- Incremental rerun validation
- Duplicate processing validation

Validation procedures:

```text
docs/validation.md
```

---

# 15. Documentation

The project documentation is maintained under `docs/`.

| File | Description |
|---|---|
| `architecture.md` | Overall Medallion architecture |
| `data_dictionary.md` | Tables and column definitions |
| `databricks_environment_setup.md` | Catalog, schemas, volumes and Databricks setup |
| `metadata_control.md` | Metadata-driven incremental processing |
| `scd_type_2.md` | Gold SCD Type 2 implementation |
| `validation.md` | Data and pipeline validation |
| `workflow_setup.md` | Databricks Jobs workflow orchestration |

Workflow image:

```text
docs/images/final_job_image.png
```

---

# 16. Error Handling

The API ingestion process supports retry handling for temporary HTTP failures such as:

```text
429
500
502
503
504
```

Failures are recorded in the audit/metadata tables.

A failed ingestion date is not considered successfully processed, allowing a subsequent workflow execution to retry the date.

---

# 17. Incremental Rerun Example

Initial load:

```text
2026-08-23 ✓
2026-08-24 ✓
2026-08-25 ✓
```

Later, a new ingestion date is available:

```text
2026-08-26
```

The metadata-driven workflow determines:

```text
23 → already processed → SKIP
24 → already processed → SKIP
25 → already processed → SKIP
26 → not processed → PROCESS
```

The same decision is independently made at each layer.

```text
RAW
 ↓
BRONZE
 ↓
SILVER
 ↓
GOLD
```

---

# 18. Project Setup Order

Use the following order when deploying the project:

### Step 1 — Databricks Environment

Read:

```text
docs/databricks_environment_setup.md
```

Create:

```text
fhir_analytics
├── raw
├── bronze
├── silver
└── gold
```

Create the required Volumes.

### Step 2 — Import Notebooks

Import the notebooks from:

```text
notebooks/
```

### Step 3 — Initial Ingestion

Run the initial ingestion for:

```text
2026-08-23
2026-08-24
2026-08-25
```

### Step 4 — Validate Metadata

Check:

```text
fhir_analytics.raw.raw_metadata
fhir_analytics.bronze.bronze_metadata
fhir_analytics.silver.silver_metadata
fhir_analytics.gold.gold_metadata
```

### Step 5 — Configure Databricks Job

Follow:

```text
docs/workflow_setup.md
```

Configure dependencies:

```text
Patient
 ↓
Encounter
 ↓
Observation
 ↓
Condition
 ↓
Bronze
 ↓
Silver
 ↓
Gold
```

### Step 6 — Validate

Follow:

```text
docs/validation.md
```

---

# 19. Final Architecture

```text
                         HAPI FHIR R4 API
                                  │
                                  ▼
                     ┌─────────────────────┐
                     │    01 INGESTION     │
                     │ Patient             │
                     │ Encounter           │
                     │ Observation         │
                     │ Condition           │
                     └──────────┬──────────┘
                                │
                                ▼
                     ┌─────────────────────┐
                     │        RAW          │
                     │ Original JSON       │
                     │ raw_metadata        │
                     │ ingestion_audit     │
                     └──────────┬──────────┘
                                │
                                ▼
                     ┌─────────────────────┐
                     │       BRONZE        │
                     │ Delta in Volume     │
                     │ bronze_metadata     │
                     └──────────┬──────────┘
                                │
                                ▼
                     ┌─────────────────────┐
                     │       SILVER        │
                     │ Clean + Deduplicate │
                     │ silver_metadata     │
                     └──────────┬──────────┘
                                │
                                ▼
                     ┌─────────────────────┐
                     │        GOLD         │
                     │ SCD2 + Analytics    │
                     │ gold_metadata       │
                     └─────────────────────┘
```

---

# 20. Key Design Principles

The project follows these principles:

1. Preserve original FHIR API responses in Raw.
2. Store Bronze data as Delta in the Bronze Volume.
3. Use metadata tables to control incremental processing.
4. Process only pending ingestion dates.
5. Skip dates that are already successfully processed.
6. Avoid workflow date parameters.
7. Keep transformations separated by Medallion layer.
8. Maintain auditability across all layers.
9. Maintain historical versions using SCD Type 2 in Gold.
10. Keep the project modular and reusable.
11. Use Databricks Jobs for orchestration.
12. Prevent unnecessary reprocessing during reruns.

---

# 21. Final Objective

The completed solution provides:

```text
FHIR API
   ↓
Incremental API ingestion
   ↓
Raw JSON preservation
   ↓
Metadata-controlled Bronze Delta data
   ↓
Cleaned and deduplicated Silver data
   ↓
SCD Type 2 + analytical Gold data
```

The core incremental-processing principle is:

> **The workflow does not decide which date to process. The metadata tables decide which ingestion dates are still pending.**
