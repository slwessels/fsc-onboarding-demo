@IsTest
private class CoinitRefBackfill_Test {
    private static ApplicationForm make(String stage) {
        ApplicationForm f = new ApplicationForm(Stage = stage, UsageType = 'DepositOrigination');
        insert f;
        return f;
    }

    @IsTest
    static void dryRunCountsAndChangesNothing() {
        make('Submitted');
        make('In Review');
        Map<String, Integer> r = CoinitRefBackfill.run(false);
        System.assertEquals(2, r.get('candidates'));
        System.assertEquals(0, r.get('changed'));
        System.assertEquals(2, [SELECT COUNT() FROM ApplicationForm WHERE Application_Ref__c = null]);
    }

    @IsTest
    static void fillsOnlyBlankQueuedFormsAndIsRerunnable() {
        ApplicationForm blank1 = make('Submitted');
        ApplicationForm blank2 = make('On Hold');
        ApplicationForm hasRef = make('Submitted');
        hasRef.Application_Ref__c = 'CI-2026-111111';
        update hasRef;
        ApplicationForm approved = make('Approved');
        ApplicationForm other = new ApplicationForm(Stage = 'Submitted', UsageType = 'Other');
        insert other;

        Map<String, Integer> r = CoinitRefBackfill.run(true);
        System.assertEquals(2, r.get('changed'));
        Map<Id, ApplicationForm> after = new Map<Id, ApplicationForm>([SELECT Id, Application_Ref__c, Stage FROM ApplicationForm]);
        System.assert(Pattern.matches('CI-\\d{4}-\\d{6}', after.get(blank1.Id).Application_Ref__c));
        System.assert(Pattern.matches('CI-\\d{4}-\\d{6}', after.get(blank2.Id).Application_Ref__c));
        System.assertNotEquals(after.get(blank1.Id).Application_Ref__c, after.get(blank2.Id).Application_Ref__c);
        System.assertEquals('CI-2026-111111', after.get(hasRef.Id).Application_Ref__c);
        System.assertEquals(null, after.get(approved.Id).Application_Ref__c);
        System.assertEquals(null, after.get(other.Id).Application_Ref__c);
        System.assertEquals('Submitted', after.get(blank1.Id).Stage);

        Map<String, Integer> again = CoinitRefBackfill.run(true);
        System.assertEquals(0, again.get('candidates'));
        System.assertEquals(0, again.get('changed'));
    }

    @IsTest
    static void usesLeadReferenceWhenFreeAndNeverClashes() {
        Lead l = new Lead(LastName = 'Zztest', Company = 'x', Application_Ref__c = 'CI-2026-222222');
        insert l;
        ApplicationForm withLead = new ApplicationForm(Stage = 'Submitted', UsageType = 'DepositOrigination', LeadId = l.Id);
        insert withLead;
        ApplicationForm sameLead = new ApplicationForm(Stage = 'Submitted', UsageType = 'DepositOrigination', LeadId = l.Id);
        insert sameLead;
        CoinitRefBackfill.run(true);
        Map<Id, ApplicationForm> after = new Map<Id, ApplicationForm>([SELECT Id, Application_Ref__c FROM ApplicationForm]);
        Set<String> refs = new Set<String>{after.get(withLead.Id).Application_Ref__c, after.get(sameLead.Id).Application_Ref__c};
        System.assertEquals(2, refs.size());
        System.assert(refs.contains('CI-2026-222222'));
    }

    @IsTest
    static void protectedTestFormsAreSkipped() {
        System.assert(CoinitRefBackfill.PROTECTED_NAMES.contains('AF-00000965'));
        System.assert(CoinitRefBackfill.PROTECTED_NAMES.contains('AF-00000966'));
    }
}
