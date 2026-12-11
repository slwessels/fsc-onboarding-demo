@IsTest
private class CoinitOnFileLookup_Test {
    private static final String REF = 'CI-2026-100001';
    private static final String EMAIL = 'onfile@example.com';
    private static final List<String> INVESTMENT_ITEMS = new List<String>{
        'Tax number permission', 'Source of funds', 'Public official answers', 'Goal', 'Risk level', 'Monthly amount' };
    private static final List<String> APPLICATION_ITEMS = new List<String>{
        'Name and contact', 'Identity check', 'Tax residency', 'Proof of address' };

    // A user who owns none of the Leads or files, like the agent user.
    private static User otherUser() {
        User u = new User(
            Username = 'onfile.' + Math.abs(Crypto.getRandomLong()) + '@example.com',
            LastName = 'Agent', Alias = 'onfile', Email = 'agent@example.com',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' WITH SYSTEM_MODE].Id,
            TimeZoneSidKey = 'Africa/Johannesburg', LocaleSidKey = 'en_ZA', EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US');
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert as system u;
        }
        return u;
    }

    private static Lead applicant(String reference, String email) {
        return new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'Thandi Demo', Email = email,
            MobilePhone = '+27825550101', Application_Ref__c = reference, ID_Number__c = '9004129999085',
            Tax_Residencies__c = 'South Africa | Tax number: DEMO-0001', Tax_Declared_At__c = System.now());
    }

    private static Lead save(Lead l) {
        insert as system l;
        return l;
    }

    private static void addFile(Id leadId, String docType, Integer daysOld) {
        ContentVersion v = new ContentVersion(Title = docType, PathOnClient = 'demo.png', Description = docType,
            VersionData = Blob.valueOf('demo'));
        insert as system v;
        Test.setCreatedDate(v.Id, System.now().addDays(-daysOld));
        Id docId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :v.Id WITH SYSTEM_MODE].ContentDocumentId;
        insert as system new ContentDocumentLink(ContentDocumentId = docId, LinkedEntityId = leadId, ShareType = 'V');
    }

    private static CoinitOnFileLookup.Request request(String reference, String email, Boolean consent) {
        CoinitOnFileLookup.Request r = new CoinitOnFileLookup.Request();
        r.applicationReference = reference;
        r.email = email;
        r.consentToReuse = consent;
        return r;
    }

    private static List<CoinitOnFileLookup.Result> run(List<CoinitOnFileLookup.Request> requests) {
        User u = otherUser();
        List<CoinitOnFileLookup.Result> results;
        System.runAs(u) {
            results = CoinitOnFileLookup.lookup(requests);
        }
        return results;
    }

    private static CoinitOnFileLookup.Result run(String reference, String email, Boolean consent) {
        return run(new List<CoinitOnFileLookup.Request>{ request(reference, email, consent) })[0];
    }

    private static Lead consentOn(Id leadId) {
        return [SELECT Reuse_Consent_At__c, Reuse_Consent_Version__c FROM Lead WHERE Id = :leadId WITH SYSTEM_MODE];
    }

    private static void assertEmpty(String status, CoinitOnFileLookup.Result r) {
        Assert.areEqual(status, r.status);
        Assert.areEqual(0, r.onFile.size() + r.outOfDate.size() + r.needed.size());
    }

    @IsTest
    static void listsWhatIsOnFileAndRecordsConsent() {
        Lead l = save(applicant(REF, EMAIL));
        addFile(l.Id, 'ID document', 0);
        addFile(l.Id, 'Proof of address', 0);
        CoinitOnFileLookup.Result r = run(' ci-2026-100001 ', ' ONFILE@example.com ', true);
        Assert.areEqual('OK', r.status);
        Assert.areEqual(APPLICATION_ITEMS, r.onFile);
        Assert.areEqual(new List<String>(), r.outOfDate);
        Assert.areEqual(INVESTMENT_ITEMS, r.needed);
        Assert.isNotNull(consentOn(l.Id).Reuse_Consent_At__c);
        Assert.areEqual('reuse-v1-2026-12', consentOn(l.Id).Reuse_Consent_Version__c);
        String output = JSON.serialize(r).toLowerCase();
        for (String value : new List<String>{ 'thandi', 'onfile@', '9004129999085', '9085', '825550101', 'ci-2026', 'demo-0001', ((String) l.Id).toLowerCase() }) {
            Assert.isFalse(output.contains(value), 'no values in the output: ' + value);
        }
    }

    @IsTest
    static void listsMissingItemsAsNeeded() {
        save(new Lead(LastName = 'Demo', Company = 'Demo', Email = EMAIL, Application_Ref__c = REF));
        CoinitOnFileLookup.Result r = run(REF, EMAIL, true);
        Assert.areEqual('OK', r.status);
        Assert.areEqual(new List<String>(), r.onFile);
        Assert.areEqual(10, r.needed.size());
    }

    @IsTest
    static void identityCheckNeedsAMatchingRecordAndAnIdDocument() {
        Lead noDocument = save(applicant('CI-2026-100002', 'a@example.com'));
        Lead surname = applicant('CI-2026-100003', 'b@example.com');
        surname.ID_Number__c = '9201189998086';
        Lead deceased = applicant('CI-2026-100004', 'c@example.com');
        deceased.ID_Number__c = '7811029997080';
        Lead invalid = applicant('CI-2026-100005', 'd@example.com');
        invalid.ID_Number__c = '9004129999086';
        for (Lead l : new List<Lead>{ surname, deceased, invalid }) {
            save(l);
            addFile(l.Id, 'ID document', 0);
        }
        List<CoinitOnFileLookup.Result> results = run(new List<CoinitOnFileLookup.Request>{
            request(noDocument.Application_Ref__c, noDocument.Email, true),
            request(surname.Application_Ref__c, surname.Email, true),
            request(deceased.Application_Ref__c, deceased.Email, true),
            request(invalid.Application_Ref__c, invalid.Email, true) });
        for (CoinitOnFileLookup.Result r : results) {
            Assert.isTrue(r.needed.contains('Identity check'));
        }
    }

    @IsTest
    static void proofOfAddressIsOutOfDateAfterNinetyDays() {
        Lead edge = save(applicant(REF, EMAIL));
        addFile(edge.Id, 'Proof of address', 90);
        Lead old = save(applicant('CI-2026-100002', 'old@example.com'));
        addFile(old.Id, 'Proof of address', 91);
        Lead renewed = save(applicant('CI-2026-100003', 'new@example.com'));
        addFile(renewed.Id, 'Proof of address', 200);
        addFile(renewed.Id, 'Proof of address', 1);
        List<CoinitOnFileLookup.Result> results = run(new List<CoinitOnFileLookup.Request>{
            request(REF, EMAIL, true), request('CI-2026-100002', 'old@example.com', true),
            request('CI-2026-100003', 'new@example.com', true) });
        Assert.isTrue(results[0].onFile.contains('Proof of address'), '90 days is still on file');
        Assert.areEqual(new List<String>{ 'Proof of address' }, results[1].outOfDate);
        Assert.isFalse(results[1].onFile.contains('Proof of address') || results[1].needed.contains('Proof of address'));
        Assert.isTrue(results[2].onFile.contains('Proof of address'), 'the newest file counts');
    }

    @IsTest
    static void wrongDetailsGiveNoMatchAndWriteNothing() {
        Lead l = save(applicant(REF, EMAIL));
        List<CoinitOnFileLookup.Result> results = run(new List<CoinitOnFileLookup.Request>{
            request(REF, 'someone.else@example.com', true), request('CI-2026-999999', EMAIL, true),
            request('', EMAIL, true), request(REF, null, true) });
        Assert.areEqual(4, results.size());
        for (CoinitOnFileLookup.Result r : results) {
            assertEmpty('NO_MATCH', r);
        }
        Assert.isNull(consentOn(l.Id).Reuse_Consent_At__c);
    }

    @IsTest
    static void noConsentMeansNoQueryAndNoWrite() {
        Lead l = save(applicant(REF, EMAIL));
        User u = otherUser();
        System.runAs(u) {
            Test.startTest();
            List<CoinitOnFileLookup.Result> results = CoinitOnFileLookup.lookup(new List<CoinitOnFileLookup.Request>{
                request(REF, EMAIL, false), request(REF, EMAIL, null) });
            Assert.areEqual(0, Limits.getQueries());
            Assert.areEqual(0, Limits.getDmlStatements());
            Test.stopTest();
            assertEmpty('CONSENT_NEEDED', results[0]);
            assertEmpty('CONSENT_NEEDED', results[1]);
        }
        Assert.isNull(consentOn(l.Id).Reuse_Consent_At__c);
    }

    @IsTest
    static void aPlantedLeadWithTheSameEmailChangesNothing() {
        save(new Lead(LastName = 'Demo', Company = 'Demo', Email = EMAIL, Application_Ref__c = REF));
        Lead planted = save(applicant('CI-2026-100002', EMAIL));
        addFile(planted.Id, 'ID document', 0);
        addFile(planted.Id, 'Proof of address', 0);
        CoinitOnFileLookup.Result r = run(REF, EMAIL, true);
        Assert.areEqual(new List<String>(), r.onFile);
        Assert.areEqual(10, r.needed.size());
        Assert.isNull(consentOn(planted.Id).Reuse_Consent_At__c);
    }

    @IsTest
    static void aConvertedLeadGivesNoMatch() {
        Lead l = save(applicant(REF, EMAIL));
        Database.LeadConvert conversion = new Database.LeadConvert();
        conversion.setLeadId(l.Id);
        conversion.setDoNotCreateOpportunity(true);
        conversion.setConvertedStatus([SELECT ApiName FROM LeadStatus WHERE IsConverted = true WITH SYSTEM_MODE LIMIT 1].ApiName);
        Assert.isTrue(Database.convertLead(conversion).isSuccess());
        assertEmpty('NO_MATCH', run(REF, EMAIL, true));
        Assert.isNull(consentOn(l.Id).Reuse_Consent_At__c);
    }

    @IsTest
    static void answersEachRequestInOrder() {
        save(applicant(REF, EMAIL));
        List<CoinitOnFileLookup.Result> results = run(new List<CoinitOnFileLookup.Request>{
            request(REF, EMAIL, false), request(REF, EMAIL, true), request(REF, 'x@example.com', true),
            request(REF, EMAIL, true) });
        List<String> statuses = new List<String>();
        for (CoinitOnFileLookup.Result r : results) {
            statuses.add(r.status);
        }
        Assert.areEqual(new List<String>{ 'CONSENT_NEEDED', 'OK', 'NO_MATCH', 'OK' }, statuses);
    }
}
