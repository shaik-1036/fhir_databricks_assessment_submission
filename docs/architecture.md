# Architecture

The project uses a four-layer Medallion architecture in Databricks.

- **Raw:** immutable API Bundle JSON files partitioned by `ingestion_date`.
- **Bronze:** structured FHIR resources in Delta, partitioned by `ingestion_date`.
- **Silver:** cleaned/deduplicated analytical records in Delta, partitioned by `ingestion_date`.
- **Gold:** SCD Type 2 history plus current reporting dimensions/facts.

The metadata tables form a control plane alongside the data plane. Each layer decides whether to process a partition before reading it.
