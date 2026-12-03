# Isolated regression test: in-memory source and temporary exports only.
suppressPackageStartupMessages({library(DBI);library(duckdb)})
if (!exists('.regnes_export_statistics')) source('code/regnes_export_statistics.R')
con <- dbConnect(duckdb(),dbdir=':memory:')
dbExecute(con,"ATTACH ':memory:' AS cat")
dbExecute(con,'CREATE TABLE cat.texts(text_ID VARCHAR PRIMARY KEY)')
dbExecute(con,"INSERT INTO cat.texts SELECT unnest(['a','b','c','d','e','f','g','h','i'])")
dbExecute(con,'CREATE TABLE cat.text_feed_date(text_ID VARCHAR,feed_ID VARCHAR,published_at VARCHAR)')
fixture <- data.frame(text_ID=c('a','a','a','b','b','c','e','f','f','g','h','i','i','orphan'),
 feed_ID=c('F1','F1','F2','F1','F1','F1','F1','F1','F1','F1','F1','F1',NA,'F2'),
 published_at=c('2026-11-01 08:00:00+00','2026-11-02 08:00:00+00','2026-11-01 08:00:00+00',
 '2026-11-01 08:00:00+00','2026-11-01 09:00:00+00','invalid','2027-01-01 08:00:00+00',
 '2026-11-03 08:00:00+00','2026-12-10 08:00:00+00','2026-11-04T00:30:00+02:00',
 '0020-05-26 00:00:00+00','2026-11-29 23:45:00+00','2026-11-30 00:05:00+00','2026-11-03 12:00:00+00'))
dbAppendTable(con,Id(catalog='cat',table='text_feed_date'),fixture)
output <- tempfile('regnes_statistics_fixture_');dir.create(output)
one <- .regnes_export_statistics(con,output,as_of_date=as.Date('2026-11-30'),data_origin='isolated_fixture')
stopifnot(one$totals$total_unique_texts==9,one$totals$dated_unique_texts==6,
 one$totals$undated_unique_texts==2,one$totals$future_only_unique_texts==1,
 one$totals$dated_publication_hour_appearances==10,
 sum(one$daily$daily_count)==6,tail(one$daily$cumulative_count,1)==6,
 one$daily$daily_count[one$daily$day==as.Date('2026-11-01')]==2,
 one$daily$daily_count[one$daily$day==as.Date('2026-11-02')]==0,
 one$daily$n_feeds[one$daily$day==as.Date('2026-11-01')]==2,
 one$daily$daily_count[one$daily$day==as.Date('2026-11-03')]==2,
 one$daily$daily_count[one$daily$day==as.Date('2026-11-30')]==0)
two <- .regnes_export_statistics(con,output,as_of_date=as.Date('2026-11-30'),data_origin='isolated_fixture')
stopifnot(identical(one$daily,two$daily),identical(one$appearances,two$appearances),
 dbGetQuery(con,'SELECT count(*) n FROM cat.texts')$n==9,
 dbGetQuery(con,'SELECT count(*) n FROM cat.text_feed_date')$n==14)
# Metadata refresh replaces stale counting definitions, preserving index details.
write.csv(data.frame(key=c('method','statistics_scope'),value=c('unchanged_index_method','old')),
 file.path(output,'REGNES_METADATA.csv'),row.names=FALSE)
write.csv(data.frame(file='regens_index_current_mw_1y.csv',column='n_news',meaning='unchanged'),
 file.path(output,'REGNES_DATA_DICTIONARY.csv'),row.names=FALSE)
.regnes_refresh_statistics_metadata(output)
meta <- read.csv(file.path(output,'REGNES_METADATA.csv'))
stopifnot(meta$value[meta$key=='method']=='unchanged_index_method',
 meta$value[meta$key=='statistics_total_unique_texts']=='9',
 meta$value[meta$key=='statistics_dated_unique_texts']=='6',
 meta$value[meta$key=='statistics_method']=='canonical_unique_text_first_publication_v1')
.regnes_validate_statistics_files(output)
cat('PASS: global uniqueness across days/hours/feeds, UTC offsets, invalid and missing dates, no-relation texts, future-only dates, old date outliers, midnight rounding, orphan relations, active feeds, repeat export, reconciled totals, index metadata preservation.\n')
# Empty installation: explicit zero totals and no invented dated rows.
dbExecute(con,'DELETE FROM cat.text_feed_date');dbExecute(con,'DELETE FROM cat.texts')
empty <- .regnes_export_statistics(con,output,as_of_date=as.Date('2026-11-30'))
stopifnot(nrow(empty$daily)==0L,empty$totals$total_unique_texts==0)
.regnes_refresh_statistics_metadata(output)
.regnes_validate_statistics_files(output)
cat('PASS: empty catalogue exports reconciled zeros with no fabricated dates.\n')
dbDisconnect(con,shutdown=TRUE)
unlink(output,recursive=TRUE)
