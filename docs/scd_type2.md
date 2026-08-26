# Gold SCD Type 2

Gold keeps historical versions for Patient, Encounter, Observation and Condition.

A new version is inserted only when the business key is new or its `record_hash` differs from the current version.

Columns:
- `record_hash`: change detector.
- `effective_start`: version start.
- `effective_end`: version end; current records use `9999-12-31 23:59:59`.
- `is_current`: current-version flag.
- `created_at`, `updated_at`: audit timestamps.

This is separate from partition-level incremental control. Metadata prevents reprocessing an already completed ingestion date; SCD2 handles actual row-level history when a changed FHIR resource arrives on a later date.
