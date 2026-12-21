@IsTest
private class CoinitCustomer360Seed_Test {
    @IsTest
    static void seedMakesTwelveWeeksAndRerunKeepsTwelve() {
        System.assertEquals(12, CoinitCustomer360Seed.run());
        System.assertEquals(12, CoinitCustomer360Seed.run());
        List<Weekly_KPI__c> rows = [SELECT Value__c, Previous_Value__c, Week_Start__c, Is_Latest__c, Is_Strip__c, Lower_Is_Better__c
            FROM Weekly_KPI__c WHERE KPI__c = :CoinitCustomer360Seed.KPI_NAME ORDER BY Week_Start__c];
        System.assertEquals(12, rows.size());
        Weekly_KPI__c latest = rows[11];
        System.assertEquals(true, latest.Is_Latest__c);
        System.assertEquals(Date.today().addDays(-7), latest.Week_Start__c);
        System.assertEquals(55.0, latest.Value__c);
        System.assertEquals(55.4, latest.Previous_Value__c);
        System.assertEquals(Date.today().addDays(-84), rows[0].Week_Start__c);
        System.assertEquals(1, [SELECT COUNT() FROM Weekly_KPI__c WHERE KPI__c = :CoinitCustomer360Seed.KPI_NAME AND Is_Latest__c = true]);
        for (Weekly_KPI__c r : rows) {
            System.assertEquals(false, r.Is_Strip__c, 'must never appear in the CEO Monday headline strip');
            System.assertEquals(true, r.Lower_Is_Better__c);
            System.assert(r.Value__c > 0 && r.Value__c < 100, 'a ratio in percent');
        }
    }

    @IsTest
    static void ceoMondayRowsSurviveSeedAndClear() {
        insert new Weekly_KPI__c(KPI__c = 'New accounts approved', Week_Start__c = Date.today().addDays(-7), Value__c = 14,
            Is_Latest__c = true, Is_Strip__c = true);
        CoinitCustomer360Seed.run();
        System.assertEquals(12, CoinitCustomer360Seed.clear());
        System.assertEquals(0, [SELECT COUNT() FROM Weekly_KPI__c WHERE KPI__c = :CoinitCustomer360Seed.KPI_NAME]);
        System.assertEquals(1, [SELECT COUNT() FROM Weekly_KPI__c WHERE KPI__c = 'New accounts approved' AND Value__c = 14]);
    }
}
