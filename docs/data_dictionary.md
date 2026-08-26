# Metadata Data Dictionary

All four metadata tables use the same control columns.

| Column | Meaning |
|---|---|
| `resource_name` | patient / encounter / observation / condition |
| `ingestion_date` | Calendar partition processed |
| `layer` | raw / bronze / silver / gold |
| `source_name` | Upstream source/table |
| `target_name` | Downstream table or audit target |
| `target_path` | Storage path or target table identifier |
| `status` | SUCCESS or FAILED |
| `record_count` | Records processed |
| `page_count` | API/raw page count when applicable |
| `extraction_timestamp` | Source extraction timestamp |
| `start_timestamp` | Layer processing start |
| `end_timestamp` | Layer processing end |
| `created_at` | Metadata record creation time |
| `error_message` | Failure detail, if any |
