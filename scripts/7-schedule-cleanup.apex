// Schedules the daily deletion of unfinished applications older than 30 days. Safe to run again.
String name = 'CoinIT unfinished application cleanup';
if ([SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name = :name AND State NOT IN ('DELETED', 'COMPLETE')] == 0) {
    System.schedule(name, '0 0 2 * * ?', new CoinitApplicationCleanup());
}
