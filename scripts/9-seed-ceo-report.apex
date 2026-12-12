// Made-up data for the CEO Monday dashboard (PRD 6). All simulated. Safe to run again:
// it deletes and rebuilds only the seed Leads (Is_Seed__c, email zzseed.*), their Application Forms,
// and the simulated campaign and customer base rows. Real test applications are never touched.
CoinitCeoSeed.Summary s = CoinitCeoSeed.run();
System.debug('Seeded ' + s.leads + ' leads, ' + s.forms + ' forms, ' + s.campaignRows + ' campaign rows, ' + s.customerRows + ' customer base rows, ' + s.kpiRows + ' weekly KPI rows.');
