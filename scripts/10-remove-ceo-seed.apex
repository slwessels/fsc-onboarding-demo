// Removes the made-up CEO Monday data (PRD 7). Deletes only seed rows: Leads with Is_Seed__c and an email starting zzseed.
// (with their Application Forms) and the rows of the three simulated objects. Real test applications are never touched.
CoinitCeoSeed.Summary s = CoinitCeoSeed.removeAll();
System.debug('Removed ' + s.leads + ' seed leads and all simulated campaign, customer base and weekly KPI rows.');
