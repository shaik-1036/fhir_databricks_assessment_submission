-- Run in Databricks SQL after a workflow execution.
SELECT 'raw' AS layer, resource_name, ingestion_date, status FROM fhir_analytics.raw.raw_metadata ORDER BY ingestion_date;
SELECT 'bronze' AS layer, resource_name, ingestion_date, status FROM fhir_analytics.bronze.bronze_metadata ORDER BY ingestion_date;
SELECT 'silver' AS layer, resource_name, ingestion_date, status FROM fhir_analytics.silver.silver_metadata ORDER BY ingestion_date;
SELECT 'gold' AS layer, resource_name, ingestion_date, status FROM fhir_analytics.gold.gold_metadata ORDER BY ingestion_date;

-- Idempotency check: there should be at most one successful control row per resource/date.
SELECT resource_name, ingestion_date, COUNT(*) AS success_rows
FROM fhir_analytics.raw.raw_metadata
WHERE status = 'SUCCESS'
GROUP BY resource_name, ingestion_date
HAVING COUNT(*) > 1;
