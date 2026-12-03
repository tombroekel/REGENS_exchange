# Unique-text statistics

`regnes_export_statistics.R` contains the same reporting functions embedded in the operational `Daily_feed_extraction.R`. Loading it defines functions only. It does not open a database, run NLP, estimate an index or publish anything.

The caller supplies a DBI/DuckDB connection with the canonical catalogue attached **read-only** as `cat`, a writable output directory, and an explicit publication-date cutoff. `cat.main.texts` is authoritative; `text_ID` is its primary key. Source dates come from `cat.main.text_feed_date`. No `news_ID` or text matching is introduced.

Each canonical text is assigned once to its earliest parseable UTC publication date. Parse failures and missing dates stay undated, future-only texts are reported separately, and recorded historical date outliers are retained. The export validates that dated + undated + future-only texts equals the catalogue count. Active feed counts and content/publication-hour appearances are separate measures.

Run the isolated, in-memory regression test from the repository root:

```r
source("code/test_statistics.R")
```

Dependencies: R packages `DBI` and `duckdb`. No production files or model assets are needed for the test. The tests cover repeated feeds/hours/days, UTC offsets, invalid and missing dates, texts without relations, future dates, old date outliers, midnight rounding, orphan source relations, empty catalogues, repeated exports, and preservation of index metadata.

The main daily script and three active full-index/export scripts were updated locally to use this implementation. The operational R script still contains all its required R functions directly. Deploy its matching server patch before the next daily publication; an older exporter would recreate the former appearance-based headline counts.

This change corrects website statistics only. The regional index retains its existing content/publication-hour scientific article unit and model specifications.
