@IsTest
private class CoinitDraftController_Test {
    private static void save(String first, Integer step, String payload) {
        CoinitDraftController.saveDraft(first, 'Demo', 'thandi.demo@example.com', 'Savings', step, payload);
    }

    @IsTest
    static void savesThenResumes() {
        save('Thandi', 2, '{"employer":"Demo Co"}');
        CoinitDraftController.Draft d = CoinitDraftController.getDraft();
        System.assertNotEquals(null, d);
        System.assertEquals('Thandi', d.firstName);
        System.assertEquals(2, d.step);
        System.assertEquals('Savings', d.accountType);
        System.assert(d.payload.contains('Demo Co'));
    }

    @IsTest
    static void savingAgainUpdatesTheSameDraft() {
        save('Thandi', 1, null);
        save('Thandi', 3, '{"a":1}');
        System.assertEquals(1, [SELECT COUNT() FROM Application_Draft__c WHERE Status__c = 'Draft']);
        System.assertEquals(3, CoinitDraftController.getDraft().step);
    }

    @IsTest
    static void completedAndDiscardedDraftsDoNotComeBack() {
        save('Thandi', 2, null);
        CoinitDraftController.completeDraft();
        System.assertEquals(null, CoinitDraftController.getDraft());
        save('Thandi', 1, null);
        CoinitDraftController.discardDraft();
        System.assertEquals(null, CoinitDraftController.getDraft());
    }

    @IsTest
    static void expiredDraftIsIgnored() {
        save('Thandi', 2, null);
        update new Application_Draft__c(Id = [SELECT Id FROM Application_Draft__c LIMIT 1].Id, Expires_On__c = Date.today().addDays(-1));
        System.assertEquals(null, CoinitDraftController.getDraft());
    }

    @IsTest
    static void rejectsBadInput() {
        try {
            CoinitDraftController.saveDraft('A', 'B', 'a@example.com', 'Gold', 1, null);
            System.assert(false, 'bad account type should fail');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Everyday'));
        }
        try {
            save('A', 1, 'not json');
            System.assert(false, 'bad payload should fail');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('could not save'));
        }
    }

    @IsTest
    static void emptyWhenNothingSaved() {
        System.assertEquals(null, CoinitDraftController.getDraft());
    }

    @IsTest
    static void worksForTheSignedInDemoCustomer() {
        List<User> customers = [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' AND IsActive = true LIMIT 1];
        if (customers.isEmpty()) {
            return;
        }
        System.runAs(customers[0]) {
            System.assertEquals(null, CoinitDraftController.getDraft());
            CoinitDraftController.saveDraft('Thandi', 'Demo', 'thandi.demo@example.com', 'Savings', 1, '{"answers":{"usPerson":"No"}}');
            System.assert(CoinitDraftController.getDraft().payload.contains('usPerson'));
            CoinitDraftController.completeDraft();
            System.assertEquals(null, CoinitDraftController.getDraft());
        }
    }
}
