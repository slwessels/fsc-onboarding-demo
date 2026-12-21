@IsTest
private class CoinitReadySeed_Test {
    @IsTest
    static void seedMakesNineCustomersAndRerunKeepsNine() {
        CoinitReadySeed.run();
        System.assertEquals(9, [SELECT COUNT() FROM Account WHERE IsPersonAccount = true AND PersonEmail LIKE 'zzdemo.ready.%']);
        System.assertEquals(9, [SELECT COUNT() FROM ApplicationForm WHERE Account.PersonEmail LIKE 'zzdemo.ready.%']);
        CoinitReadySeed.run();
        System.assertEquals(9, [SELECT COUNT() FROM Account WHERE IsPersonAccount = true AND PersonEmail LIKE 'zzdemo.ready.%']);
        System.assertEquals(9, [SELECT COUNT() FROM ApplicationForm WHERE Account.PersonEmail LIKE 'zzdemo.ready.%']);
        System.assertEquals(1, [SELECT COUNT() FROM FinancialAccount WHERE FinancialAccountNumber LIKE 'ZZRDY-%']);
    }

    @IsTest
    static void otherRecordsSurviveSeedAndClear() {
        Id rt = [SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true AND IsActive = true LIMIT 1].Id;
        Account other = new Account(RecordTypeId = rt, FirstName = 'Thandi', LastName = 'Demo', PersonEmail = 'zzdemo.thandi.keep@example.com');
        insert other;
        insert new ApplicationForm(UsageType = 'DepositOrigination', Title = 'Keep me', Stage = 'Approved', AccountId = other.Id,
            Application_Ref__c = 'CI-TEST-KEEP', CompletionDate = Date.today().addDays(-60));
        insert new Case(AccountId = other.Id, Subject = 'Keep case', Status = 'New');
        CoinitReadySeed.run();
        CoinitReadySeed.clear();
        System.assertEquals(0, [SELECT COUNT() FROM Account WHERE PersonEmail LIKE 'zzdemo.ready.%']);
        System.assertEquals(0, [SELECT COUNT() FROM FinancialAccount WHERE FinancialAccountNumber LIKE 'ZZRDY-%']);
        System.assertEquals(1, [SELECT COUNT() FROM Account WHERE Id = :other.Id]);
        System.assertEquals(1, [SELECT COUNT() FROM ApplicationForm WHERE Application_Ref__c = 'CI-TEST-KEEP']);
        System.assertEquals(1, [SELECT COUNT() FROM Case WHERE AccountId = :other.Id]);
    }
}
