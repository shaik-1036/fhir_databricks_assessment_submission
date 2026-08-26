# Workflow Setup

1. Import the seven notebooks into the Databricks workspace or Git folder.
2. Update the placeholder notebook paths in the workflow JSON.
3. Use a Databricks runtime with Delta support.
4. Ensure the workspace has access to the Unity Catalog volume:
   `/Volumes/fhir_analytics/raw/fhir_raw_files`
   and can create/use the `fhir_analytics` schemas.
5. Create a single scheduled Job with no parameters.
6. Preserve the dependency order:
   Patient -> Encounter -> Observation -> Condition -> Bronze -> Silver -> Gold.

No job parameter is required. The notebooks discover work from metadata.
