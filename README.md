# RegNeS 2.0 index data

The initial rebuilt release replaced the previous index export with a full recalculation from the rebuilt RegNeS 2.0 database. It contained **31,745 region-month estimates from November 2019 through November 2026**. No previous index values were appended.

December 2026 was absent from that initial export because no valid target-month estimate was available. Current coverage and provisional status are recorded in `REGNES_METADATA.csv` and `REGNES_INDEX_MONTHS.csv`; no zero or carried-forward value is inserted for an unestimable month. The export timestamp is not the final estimated month.

## Files

- `regens_index_current_mw_1y.csv`: the original seven index columns, with one row per NUTS region and target month.
- `REGNES_STATS.csv`: canonical unique-text daily counts and cumulative dated unique texts; each text is assigned once to its earliest parseable UTC publication date. `n_feeds` retains active-feed coverage on the actual publication day.
- `REGNES_APPEARANCES.csv`: the former content/publication-hour appearance counts, clearly separated from unique-text totals.
- `REGNES_TOTALS.csv`: total canonical texts, dated unique texts, undated texts and future-only texts, with explicit snapshot provenance.
- `REGNES_METADATA.csv`: methods, source reference fingerprints, requested period and final estimated month.
- `REGNES_INDEX_MONTHS.csv`: estimation windows, sample sizes, region coverage, timings and provisional/unestimated-month status.
- `REGNES_DATA_DICTIONARY.csv`: definitions of the published variables.
- `REGNES_R_PACKAGES.csv`: package versions recorded during export.
- `last_update_test.txt`: export timestamp.

## Method and interpretation

The index retains the existing rolling-window fixed-effects specification: a window from the target month end minus one calendar year through that month end (inclusive), economic classification probability greater than 0.43, and sentiment equal to the expected five-star score. Separate economic/other-news Gaussian models estimate region-month and newspaper effects. Region-month groups with fewer than three model observations are removed iteratively. REGENS_NET consists of scaled residuals from regressing the economic effects on the other-news effects over the common effects in each window.

The regional index retains its existing **canonical text_ID plus UTC publication time rounded to the nearest hour** article unit. Repeated appearances across feeds do not automatically create additional regional counts, and articles assigned to multiple regions can contribute to multiple regional counts. The website statistics use a separate unique-content unit: `REGNES_STATS.csv` counts each canonical text_ID once, on its earliest parseable UTC publication day. The full catalogue total is in `REGNES_TOTALS.csv`. Dated publication-hour appearances are retained separately in `REGNES_APPEARANCES.csv`.

The existing rule-based geographic assignments are used for the regional model. Existing NLP results were reused; UDPipe was not required or recomputed.

## Statistics date coverage

The statistics retain the recorded publication dates, including very early and apparently erroneous outliers (one is written as `20-05-26`, year 0020); these are not silently filtered or recoded. Each text is assigned once to its earliest parseable UTC publication date. Missing dates are not replaced with scrape dates. The cumulative daily series excludes undated and future-only texts; these categories are reported separately and reconcile to the complete canonical-text total. Repeated or revised source dates can make the appearance total substantially larger. Statistics cover all countries and feeds, without an NLP/geography filter. Apply an explicit reporting-period filter when plotting contemporary dates.

## Transition from the previous series

The rebuilt data and counting concept are not numerically interchangeable with the historical news_ID-based series. An archived-file comparison on 27,599 matching region-month observations (November 2019 through December 2025) found a Pearson correlation of **0.810** for REGENS_NET overall, **0.914** before 2025, and **0.248** during 2025. January–September 2025 showed particularly large differences (pooled correlation **0.037**). These are descriptive comparisons, not evidence that the underlying causes have been isolated or that the series are historically equivalent.

Those comparison files are not identical to the immediately preceding Git version, which contained only June–November 2026. Previous Git versions remain available in repository history. For research, cite the particular commit and treat this replacement as a data-version change rather than silently splicing old and new monthly values.

No database files, raw news archives, model weights, SMTP settings, credentials or runtime work files are distributed in this repository. Subsequent server updates publish the index and its metadata together after processing succeeds.

## Statistics correction and snapshot provenance

On 2026-12-03, the headline statistics were corrected from publication-hour appearances to globally unique canonical texts. Previously the same text could enter the total repeatedly when feeds supplied different dates. This reporting correction does not change the regional index, its `n_news`/`n_news_econ` unit, any model or any NLP result.

Read `statistics_snapshot_date`, `statistics_data_origin` and `statistics_catalog_snapshot_utc` in `REGNES_METADATA.csv` alongside `REGNES_TOTALS.csv`. The initial corrected statistics use the audited local catalogue snapshot from 2026-11-30; the index may contain newer server estimates. The updated daily exporter refreshes the statistics from the server after the code patch is installed. `last_update_test.txt` and the index snapshot date are not evidence that the separate statistics snapshot includes those newer source records.

The identity is: total_unique_texts = dated_unique_texts + undated_unique_texts + future_only_unique_texts. The final cumulative_count equals dated_unique_texts. Active-feed coverage is independent of the number of first-publication texts. Dates can be revised on re-export if an earlier recorded publication date becomes available.

The reporting implementation and isolated regression test are supplied in `code/`.
