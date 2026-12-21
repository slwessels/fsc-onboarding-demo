// Made-up weekly cost-to-income ratio for the "Customer 360 (synthetic)" dashboard. Illustrative only. Safe to run again:
// it deletes and rebuilds only Weekly_KPI__c rows whose KPI is "Cost-to-income % (illustrative)". CEO Monday rows are never touched.
// The CEO Monday seed (scripts/9 and 10) deletes every Weekly_KPI__c row, so run this again after it. Expect 12 rows, latest 55.0.
Integer n = CoinitCustomer360Seed.run();
System.debug('Seeded ' + n + ' illustrative cost-to-income rows.');
