# Validation Checklist

- Raw: verify `raw_metadata` has SUCCESS for 2026-08-23/24/25 after the first run.
- Raw rerun: verify no additional SUCCESS control record is created for an already completed date and no JSON pages are rewritten.
- Next run: verify the next missing calendar date is selected automatically.
- Bronze: verify only Raw SUCCESS dates absent from `bronze_metadata` are read.
- Silver: verify only Bronze SUCCESS dates absent from `silver_metadata` are read.
- Gold: verify only Silver SUCCESS dates absent from `gold_metadata` are processed.
- Check all four metadata tables for start/end timestamps, counts and target names.
- Validate SCD2: at most one `is_current=true` row per business key.
- Validate reporting tables are sourced from Gold, not Raw/Bronze.
