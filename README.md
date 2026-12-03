# RegNeS 2.0 index data

The initial rebuilt release replaced the previous index export with a full recalculation from the rebuilt RegNeS 2.0 database. It contained **31,745 region-month estimates from November 2019 through November 2026**. No previous index values were appended.

December 2026 was absent from that initial export because no valid target-month estimate was available. Current coverage and provisional status are recorded in `REGNES_METADATA.csv` and `REGNES_INDEX_MONTHS.csv`; no zero or carried-forward value is inserted for an unestimable month. The export timestamp is not the final estimated month.

## Files

- `regens_index_current_mw_1y.csv`: the original seven index columns, with one row per NUTS region and target month.
- `REGNES_STATS.csv`: daily source statistics (`day`, `daily_count`, `n_feeds`, `cumulative_count`) across all countries and feeds in the rebuilt database.
- `REGNES_METADATA.csv`: methods, source reference fingerprints, requested period and final estimated month.
- `REGNES_INDEX_MONTHS.csv`: estimation windows, sample sizes, region coverage, timings and provisional/unestimated-month status.
- `REGNES_DATA_DICTIONARY.csv`: definitions of the published variables.
- `REGNES_R_PACKAGES.csv`: package versions recorded during export.
- `last_update_test.txt`: export timestamp.

## Method and interpretation

The index retains the existing rolling-window fixed-effects specification: a window from the target month end minus one calendar year through that month end (inclusive), economic classification probability greater than 0.43, and sentiment equal to the expected five-star score. Separate economic/other-news Gaussian models estimate region-month and newspaper effects. Region-month groups with fewer than three model observations are removed iteratively. REGENS_NET consists of scaled residuals from regressing the economic effects on the other-news effects over the common effects in each window.

The rebuilt counting unit is **canonical text_ID plus UTC publication time rounded to the nearest hour**. Repeated appearances across feeds do not automatically create additional article counts within a region. Articles assigned to multiple regions can contribute to multiple regional counts. `n_news` and `n_news_econ` are therefore distinct from the all-source daily statistics. The statistics' cumulative count sums daily article-appearance counts; it is not a global count of distinct text_IDs.

The existing rule-based geographic assignments are used for the regional model. Existing NLP results were reused; UDPipe was not required or recomputed.

## Statistics date coverage

The statistics retain the publication dates recorded in the source database, including very early and apparently erroneous date outliers (one is written as `20-05-26`, year 0020). They were not silently filtered or recoded for this release. These dates must not be interpreted as the start of newspaper collection. The all-source statistics also include records outside the index period and sources that do not contribute to the regional estimates. Cumulative counts include those dated source relations. Apply an explicit reporting-period filter when plotting a contemporary time axis.

## Transition from the previous series

The rebuilt data and counting concept are not numerically interchangeable with the historical news_ID-based series. An archived-file comparison on 27,599 matching region-month observations (November 2019 through December 2025) found a Pearson correlation of **0.810** for REGENS_NET overall, **0.914** before 2025, and **0.248** during 2025. January–September 2025 showed particularly large differences (pooled correlation **0.037**). These are descriptive comparisons, not evidence that the underlying causes have been isolated or that the series are historically equivalent.

Those comparison files are not identical to the immediately preceding Git version, which contained only June–November 2026. Previous Git versions remain available in repository history. For research, cite the particular commit and treat this replacement as a data-version change rather than silently splicing old and new monthly values.

No database files, raw news archives, model weights, SMTP settings, credentials or runtime work files are distributed in this repository. Subsequent server updates publish the index and its metadata together after processing succeeds.
