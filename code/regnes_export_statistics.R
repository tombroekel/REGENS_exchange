# Reporting only. This does not change canonical texts, publication relations,
# NLP, geographic assignments, article units or the regional index estimator.
.regnes_export_statistics <- function(con, output_dir, catalog='cat',
    as_of_date=Sys.Date(), data_origin='current_database', catalog_snapshot_utc='') {
  stopifnot(length(as_of_date)==1L, !is.na(as.Date(as_of_date)),
            grepl('^[A-Za-z][A-Za-z0-9_]*$',catalog))
  as_of_date <- as.Date(as_of_date)
  cutoff <- as.character(DBI::dbQuoteString(con,as.character(as_of_date)))
  texts <- paste0(catalog,'.main.texts')
  relations <- paste0(catalog,'.main.text_feed_date')
  # The minimum is over ALL parseable publication dates, before the snapshot
  # filter. Missing/invalid dates stay missing. Scrape dates are never substituted.
  message('Statistics: earliest UTC publication date per canonical text (reporting only).')
  DBI::dbExecute(con,paste0(
    'CREATE TEMP TABLE regnes_stats_first_publication AS SELECT text_ID,',
    'min(CAST(make_timestamp(epoch_us(try_cast(published_at AS TIMESTAMPTZ))) AS DATE)) AS first_day ',
    'FROM ',relations,' GROUP BY text_ID'))
  on.exit(DBI::dbExecute(con,'DROP TABLE IF EXISTS regnes_stats_first_publication'),add=TRUE)
  # The catalogue is authoritative: include texts with no source date, and do
  # not count orphan source relations as additional canonical texts.
  days <- DBI::dbGetQuery(con,paste0(
    'SELECT p.first_day AS day,count(*) AS unique_texts FROM ',texts,' t ',
    'LEFT JOIN regnes_stats_first_publication p USING(text_ID) GROUP BY p.first_day ORDER BY p.first_day'))
  days$unique_texts <- as.numeric(days$unique_texts)
  catalogue_count <- as.numeric(DBI::dbGetQuery(con,paste0('SELECT count(*) n FROM ',texts))$n)
  stopifnot(sum(days$unique_texts)==catalogue_count)
  dated <- !is.na(days$day)
  eligible <- dated & days$day<=as_of_date
  undated_count <- sum(days$unique_texts[!dated])
  future_count <- sum(days$unique_texts[dated & !eligible])
  dated_count <- sum(days$unique_texts[eligible])
  DBI::dbExecute(con,'DROP TABLE regnes_stats_first_publication')
  message('Statistics: separately labelled dated appearances and active feeds.')
  appearances <- DBI::dbGetQuery(con,paste0(
    'WITH p AS (SELECT text_ID,feed_ID,',
    'make_timestamp(epoch_us(try_cast(published_at AS TIMESTAMPTZ))) ts FROM ',relations,'), ',
    'daily AS (SELECT CAST(ts AS DATE) AS day,',
    "count(DISTINCT (text_ID,date_trunc('hour',ts+INTERVAL '30 minutes'))) AS daily_appearance_count,",
    'count(DISTINCT feed_ID) AS n_feeds FROM p WHERE ts IS NOT NULL AND CAST(ts AS DATE)<=DATE ',cutoff,
    ' GROUP BY day) SELECT *,sum(daily_appearance_count) OVER(ORDER BY day) AS cumulative_appearance_count ',
    'FROM daily ORDER BY day'))
  appearances$daily_appearance_count <- as.numeric(appearances$daily_appearance_count)
  appearances$cumulative_appearance_count <- as.numeric(appearances$cumulative_appearance_count)
  daily <- days[eligible,c('day','unique_texts'),drop=FALSE]
  names(daily)[2] <- 'daily_count'
  # Keep active-feed coverage on each actual publication day, including days on
  # which every appearance is a repeat of an already counted canonical text.
  daily <- merge(daily,appearances[c('day','n_feeds')],by='day',all=TRUE,sort=TRUE)
  daily$daily_count[is.na(daily$daily_count)] <- 0
  daily$n_feeds[is.na(daily$n_feeds)] <- 0
  daily$cumulative_count <- cumsum(daily$daily_count)
  appearance_total <- sum(appearances$daily_appearance_count)
  totals <- data.frame(snapshot_date=as_of_date,
    generated_at_utc=format(Sys.time(),tz='UTC',usetz=TRUE),data_origin=data_origin,
    catalog_snapshot_utc=catalog_snapshot_utc,total_unique_texts=catalogue_count,
    dated_unique_texts=dated_count,undated_unique_texts=undated_count,
    future_only_unique_texts=future_count,dated_publication_hour_appearances=appearance_total)
  stopifnot(sum(daily$daily_count)==dated_count,
    catalogue_count==dated_count+undated_count+future_count,
    !anyNA(daily),!anyDuplicated(daily$day),all(daily$daily_count>=0),
    identical(as.numeric(daily$cumulative_count),cumsum(as.numeric(daily$daily_count))),
    all(daily$cumulative_count<=catalogue_count))
  dir.create(output_dir,recursive=TRUE,showWarnings=FALSE)
  write.csv(daily,file.path(output_dir,'REGNES_STATS.csv'),row.names=FALSE,na='')
  write.csv(appearances,file.path(output_dir,'REGNES_APPEARANCES.csv'),row.names=FALSE,na='')
  write.csv(totals,file.path(output_dir,'REGNES_TOTALS.csv'),row.names=FALSE,na='')
  message('Statistics reconciled: ',catalogue_count,' unique texts = ',dated_count,
          ' dated + ',undated_count,' undated + ',future_count,' future-only.')
  invisible(list(daily=daily,appearances=appearances,totals=totals))
}

.regnes_statistics_dictionary <- function(dictionary) {
  definition <- names(dictionary)[3]
  dictionary <- dictionary[!dictionary$file %in% c('REGNES_STATS.csv','REGNES_APPEARANCES.csv','REGNES_TOTALS.csv'),,drop=FALSE]
  extra <- data.frame(file=c(rep('REGNES_STATS.csv',4),rep('REGNES_APPEARANCES.csv',4),rep('REGNES_TOTALS.csv',9)),
    column=c('day','daily_count','n_feeds','cumulative_count',
      'day','daily_appearance_count','n_feeds','cumulative_appearance_count',
      'snapshot_date','generated_at_utc','data_origin','catalog_snapshot_utc','total_unique_texts',
      'dated_unique_texts','undated_unique_texts','future_only_unique_texts','dated_publication_hour_appearances'),
    meaning=c('Earliest parseable UTC publication day assigned once per canonical text_ID; old recorded date outliers retained',
      'Canonical text_IDs first published on this day; each text counted once over the full series',
      'Active nonmissing feed IDs with dated appearances on this actual publication day; independent of first-text counts',
      'Cumulative dated unique text_IDs; excludes undated texts and texts first dated after snapshot_date',
      'Actual UTC publication day; source date outliers retained',
      'Distinct (text_ID, rounded UTC publication hour) within this publication day, across feeds',
      'Active nonmissing feed IDs with dated appearances on this day',
      'Cumulative dated appearances; repeated texts can contribute on multiple hours or days',
      'Publication-date cutoff for this statistics snapshot; separate from index update date',
      'Time these statistics were exported, in UTC',
      'Database snapshot provenance; local audited snapshot may lag the server index',
      'Modification time of the source catalogue snapshot, in UTC',
      'All canonical texts: COUNT(*) FROM texts; primary key text_ID',
      'Unique texts whose earliest parseable UTC publication date is at or before snapshot_date',
      'Canonical texts with no parseable publication date, including texts without a source relation',
      'Canonical texts whose earliest parseable publication date is after snapshot_date',
      'Dated appearance total through snapshot_date; not the number of unique texts'),stringsAsFactors=FALSE)
  names(extra)[3] <- definition
  rbind(dictionary,extra)
}

.regnes_refresh_statistics_metadata <- function(output_dir) {
  totals <- read.csv(file.path(output_dir,'REGNES_TOTALS.csv'),stringsAsFactors=FALSE)
  stopifnot(nrow(totals)==1L)
  path <- file.path(output_dir,'REGNES_METADATA.csv')
  metadata <- read.csv(path,stringsAsFactors=FALSE)
  values <- list(statistics_method='canonical_unique_text_first_publication_v1',
    statistics_scope='All countries/feeds; each canonical text_ID once on its earliest parseable UTC publication date; no NLP/geo restriction',
    statistics_counting_unit='One canonical text_ID across all days; no publication-hour multiplication',
    statistics_feed_scope='n_feeds: active feeds on each actual publication day, including repeat appearances',
    statistics_date_policy='No scrape-date substitution; recorded date outliers retained; undated and future-only texts accounted separately',
    statistics_index_policy='Reporting correction only; regional content/publication-hour article unit and all index values unchanged')
  for (name in names(totals)) values[[paste0('statistics_',name)]] <- as.character(totals[[name]][1])
  for (name in names(values)) {
    if (name %in% metadata$key) metadata$value[metadata$key==name] <- values[[name]]
    else metadata <- rbind(metadata,data.frame(key=name,value=values[[name]]))
  }
  write.csv(metadata,path,row.names=FALSE,na='')
  dictionary_path <- file.path(output_dir,'REGNES_DATA_DICTIONARY.csv')
  dictionary <- .regnes_statistics_dictionary(read.csv(dictionary_path,stringsAsFactors=FALSE))
  write.csv(dictionary,dictionary_path,row.names=FALSE,na='')
  invisible(metadata)
}

.regnes_statistics_readme <- function(lines) {
  lines[grepl('^- `REGNES_STATS.csv`:',lines)] <- '- `REGNES_STATS.csv`: canonical unique-text daily counts and cumulative dated unique texts; each text is assigned once to its earliest parseable UTC publication date. `n_feeds` retains active-feed coverage on the actual publication day.'
  new_files <- c('- `REGNES_TOTALS.csv`: total canonical texts, dated unique texts, undated texts and future-only texts, with explicit snapshot provenance.',
    '- `REGNES_APPEARANCES.csv`: the former content/publication-hour appearance counts, clearly separated from unique-text totals.')
  for (line in new_files) if (!any(lines==line)) {
    position <- which(grepl('^- `REGNES_STATS.csv`:',lines))
    lines <- append(lines,line,after=if(length(position))position[1] else length(lines))
  }
  at <- grepl('^The rebuilt counting unit is',lines)
  lines[at] <- 'The regional index retains its existing **canonical text_ID plus UTC publication time rounded to the nearest hour** article unit. Repeated appearances across feeds do not automatically create additional regional counts, and articles assigned to multiple regions can contribute to multiple regional counts. The website statistics use a separate unique-content unit: `REGNES_STATS.csv` counts each canonical text_ID once, on its earliest parseable UTC publication day. The full catalogue total is in `REGNES_TOTALS.csv`. Dated publication-hour appearances are retained separately in `REGNES_APPEARANCES.csv`.'
  at <- grepl('^The statistics retain the publication dates',lines)
  lines[at] <- 'The statistics retain the recorded publication dates, including very early and apparently erroneous outliers (one is written as `20-05-26`, year 0020); these are not silently filtered or recoded. Each text is assigned once to its earliest parseable UTC publication date. Missing dates are not replaced with scrape dates. The cumulative daily series excludes undated and future-only texts; these categories are reported separately and reconcile to the complete canonical-text total. Repeated or revised source dates can make the appearance total substantially larger. Statistics cover all countries and feeds, without an NLP/geography filter. Apply an explicit reporting-period filter when plotting contemporary dates.'
  heading <- '## Statistics correction and snapshot provenance'
  start <- match(heading,lines)
  if (!is.na(start)) {
    end <- which(seq_along(lines)>start & grepl('^## ',lines))
    stop_at <- if(length(end))min(end)-1L else length(lines)
    lines <- lines[-seq.int(start,stop_at)]
  }
  while(length(lines) && !nzchar(tail(lines,1))) lines <- head(lines,-1)
  c(lines,'',heading,'',
    'On 2026-12-03, the headline statistics were corrected from publication-hour appearances to globally unique canonical texts. Previously the same text could enter the total repeatedly when feeds supplied different dates. This reporting correction does not change the regional index, its `n_news`/`n_news_econ` unit, any model or any NLP result.',
    '',
    'Read `statistics_snapshot_date`, `statistics_data_origin` and `statistics_catalog_snapshot_utc` in `REGNES_METADATA.csv` alongside `REGNES_TOTALS.csv`. The initial corrected statistics use the audited local catalogue snapshot from 2026-11-30; the index may contain newer server estimates. The updated daily exporter refreshes the statistics from the server after the code patch is installed. `last_update_test.txt` and the index snapshot date are not evidence that the separate statistics snapshot includes those newer source records.',
    '',
    'The identity is: total_unique_texts = dated_unique_texts + undated_unique_texts + future_only_unique_texts. The final cumulative_count equals dated_unique_texts. Active-feed coverage is independent of the number of first-publication texts. Dates can be revised on re-export if an earlier recorded publication date becomes available.',
    '',
    'The reporting implementation and isolated regression test are supplied in `code/`.')
}

# Refuse to publish a stale appearance total as a unique-text statistic.
.regnes_validate_statistics_files <- function(directory) {
  daily <- read.csv(file.path(directory,'REGNES_STATS.csv'),stringsAsFactors=FALSE)
  totals <- read.csv(file.path(directory,'REGNES_TOTALS.csv'),stringsAsFactors=FALSE)
  appearances <- read.csv(file.path(directory,'REGNES_APPEARANCES.csv'),stringsAsFactors=FALSE)
  metadata <- read.csv(file.path(directory,'REGNES_METADATA.csv'),stringsAsFactors=FALSE)
  required <- c('total_unique_texts','dated_unique_texts','undated_unique_texts',
    'future_only_unique_texts','dated_publication_hour_appearances')
  stopifnot(nrow(totals)==1L,all(required%in%names(totals)),
    !anyNA(totals[required]),all(unlist(totals[required])>=0),
    identical(names(daily),c('day','daily_count','n_feeds','cumulative_count')),
    !anyNA(daily),!anyDuplicated(daily$day),all(daily$daily_count>=0),
    identical(as.numeric(daily$cumulative_count),cumsum(as.numeric(daily$daily_count))),
    sum(daily$daily_count)==totals$dated_unique_texts,
    totals$total_unique_texts==totals$dated_unique_texts+totals$undated_unique_texts+totals$future_only_unique_texts,
    sum(appearances$daily_appearance_count)==totals$dated_publication_hour_appearances,
    identical(as.numeric(appearances$cumulative_appearance_count),cumsum(as.numeric(appearances$daily_appearance_count))),
    identical(metadata$value[metadata$key=='statistics_method'],'canonical_unique_text_first_publication_v1'),
    identical(metadata$value[metadata$key=='statistics_total_unique_texts'],as.character(totals$total_unique_texts)),
    identical(metadata$value[metadata$key=='statistics_snapshot_date'],as.character(totals$snapshot_date)))
  invisible(TRUE)
}


