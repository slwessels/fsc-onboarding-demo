@IsTest
private class CoinitApplicationCleanup_Test {
    private static Lead application(String name, String status, Integer daysAgo) {
        return new Lead(LastName = name, Company = name, Application_Status__c = status,
            Application_Saved_At__c = daysAgo == null ? null : System.now().addDays(-daysAgo));
    }

    @IsTest
    static void deletesOnlyOldUnfinishedApplicationsAndTheirFiles() {
        List<Lead> leads = new List<Lead>{
            application('Old', 'In progress', 31),
            application('Recent', 'In progress', 29),
            application('Sent', 'Submitted', 90),
            application('Waiting', null, null)
        };
        insert as system leads;
        List<ContentVersion> files = new List<ContentVersion>();
        for (Integer i = 0; i < 2; i++) {
            files.add(new ContentVersion(Title = 'File ' + i, PathOnClient = 'file' + i + '.txt', VersionData = Blob.valueOf('made up'), FirstPublishLocationId = leads[i].Id));
        }
        insert as system files;

        Test.startTest();
        Database.executeBatch(new CoinitApplicationCleanup());
        Test.stopTest();

        Set<String> left = new Set<String>();
        for (Lead l : [SELECT LastName FROM Lead WHERE Id IN :leads WITH SYSTEM_MODE]) {
            left.add(l.LastName);
        }
        Assert.areEqual(new Set<String>{ 'Recent', 'Sent', 'Waiting' }, left);
        Assert.areEqual(1, [SELECT COUNT() FROM ContentDocument WHERE Title IN ('File 0', 'File 1') WITH SYSTEM_MODE]);
    }

    @IsTest
    static void canBeScheduled() {
        Test.startTest();
        Id job = System.schedule('CoinIT cleanup test', '0 0 3 * * ?', new CoinitApplicationCleanup());
        Test.stopTest();
        Assert.isNotNull(job);
    }
}
