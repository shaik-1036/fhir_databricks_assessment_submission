# Metadata Control Design

Each layer has a metadata table with one logical control record per `resource_name + ingestion_date`.

A `SUCCESS` row is the completion marker. The pipeline never treats a failed date as complete.

Raw also retains the existing `ingestion_audit` table for page/file-level traceability.

The metadata table is deliberately separate from the data tables so control decisions are cheap and deterministic:
- Raw checks `raw_metadata` before calling the API.
- Bronze checks `raw_metadata` and `bronze_metadata` before reading a raw partition.
- Silver checks `bronze_metadata` and `silver_metadata` before reading a Bronze partition.
- Gold checks `silver_metadata` and `gold_metadata` before reading a Silver partition.

No `RUN_DATE`, `START_DATE`, `END_DATE`, or Databricks widgets are used.
