// Removes the made-up cost-to-income rows of the "Customer 360 (synthetic)" dashboard. Touches no other Weekly_KPI__c row.
Integer n = CoinitCustomer360Seed.clear();
System.debug('Removed ' + n + ' illustrative cost-to-income rows.');
