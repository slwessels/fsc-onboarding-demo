@IsTest
private class CoinitApplicationController_Test {
    private static final String ID = '9004129999085';
    private static final String SA_ROW = '{"taxNumber":"******1234 (looked up, ref L-ABC123)"}';
    private static final String ROWS = '[{"country":"South Africa","taxNumber":"******1234 (looked up, ref L-ABC123)"}]';

    private static User guestUser() {
        return [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User' WITH SYSTEM_MODE];
    }

    // Today as the guest sees it; the guest's time zone can put it a day away from the admin's.
    private static Date guestToday() {
        Date d;
        System.runAs(guestUser()) {
            d = Date.today();
        }
        return d;
    }

    private static User demoCustomer() {
        return [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' AND IsActive = true WITH SYSTEM_MODE LIMIT 1];
    }

    private static CoinitApplicationController.Started begin(String email) {
        return CoinitApplicationController.start('Thandi', 'Example', email, '082 555 0101', ID, 'Savings', true, true, null, null);
    }

    private static void giveAddress(CoinitApplicationController.Started started) {
        CoinitApplicationController.saveAddress(started.reference, started.resumeCode, '12 Example Street', 'Sampleville', 'Cape Town', 'Western Cape', '8001');
    }

    // Runs without sharing, so it also works inside a guest run, where a Lead cannot be seen.
    private without sharing class Sys {
        // The two photos a submit needs, put straight on the Lead.
        void addPhotos(String reference) {
            Id leadId = [SELECT Id FROM Lead WHERE Application_Ref__c = :reference WITH SYSTEM_MODE].Id;
            if ([SELECT COUNT() FROM Attachment WHERE ParentId = :leadId WITH SYSTEM_MODE] == 0) {
                insert as system new List<Attachment>{
                    new Attachment(ParentId = leadId, Name = 'id.png', Description = 'ID document', Body = Blob.valueOf('x')),
                    new Attachment(ParentId = leadId, Name = 'proof.png', Description = 'Proof of address', Body = Blob.valueOf('x'))
                };
            }
        }

        void setPhotos(String reference, List<String> descriptions) {
            Id leadId = [SELECT Id FROM Lead WHERE Application_Ref__c = :reference WITH SYSTEM_MODE].Id;
            delete as system [SELECT Id FROM Attachment WHERE ParentId = :leadId WITH SYSTEM_MODE];
            List<Attachment> added = new List<Attachment>();
            for (String description : descriptions) {
                added.add(new Attachment(ParentId = leadId, Name = 'p.png', Description = description, Body = Blob.valueOf('x')));
            }
            insert as system added;
        }
    }

    private static void addPhotos(String reference) {
        new Sys().addPhotos(reference);
    }

    private static Lead leadFor(String reference) {
        return [SELECT Id, FirstName, LastName, Email, MobilePhone, ID_Number__c, Is_WhatsApp__c, WhatsApp_Consent__c, WhatsApp_Consent_At__c,
                    WhatsApp_Consent_Version__c, Application_Status__c, Application_Step__c, Application_Account_Type__c, Application_Answers__c,
                    Application_Saved_At__c, Resume_Code_Hash__c, Description, Home_Street__c, Home_Suburb__c, Home_City__c, Home_Province__c, Home_Postal_Code__c, Tax_Residencies__c, Tax_Declared_At__c, US_Person__c, Tax_Review_Required__c
                FROM Lead WHERE Application_Ref__c = :reference WITH SYSTEM_MODE];
    }

    private static Integer applications() {
        return [SELECT COUNT() FROM Lead WHERE Application_Status__c != null WITH SYSTEM_MODE];
    }

    // Counts how many of the calls that need the secret are refused with the same plain message.
    private static List<String> refusals(String reference, String code) {
        List<String> messages = new List<String>();
        try {
            CoinitApplicationController.Saved opened = CoinitApplicationController.resume(reference, code);
            if (opened.problem != null) {
                messages.add(opened.problem);
            }
        } catch (AuraHandledException e) {
            messages.add(e.getMessage());
        }
        try {
            CoinitApplicationController.saveAboutYou(reference, code, 'Changed', 'Name', 'changed@example.com', '0825550102', '', 'Everyday', false, false);
        } catch (AuraHandledException e) {
            messages.add(e.getMessage());
        }
        try {
            CoinitApplicationController.saveAddress(reference, code, '1 Changed Road', 'Changed', 'Durban', 'KwaZulu-Natal', '4001');
        } catch (AuraHandledException e) {
            messages.add(e.getMessage());
        }
        try {
            CoinitApplicationController.saveSouthAfricanTax(reference, code, SA_ROW);
        } catch (AuraHandledException e) {
            messages.add(e.getMessage());
        }
        try {
            CoinitApplicationController.submit(reference, code, false, ROWS, true);
        } catch (AuraHandledException e) {
            messages.add(e.getMessage());
        }
        return messages;
    }

    @IsTest
    static void guestScreenOneThenSubmitKeepsOneLead() {
        CoinitApplicationController.Started started;
        CoinitApplicationController.Saved resumed;
        String submitted;
        Lead afterStart;
        System.runAs(guestUser()) {
            started = begin('journey@example.com');
        }
        afterStart = leadFor(started.reference);
        System.runAs(guestUser()) {
            giveAddress(started);
            CoinitApplicationController.saveSouthAfricanTax(started.reference, started.resumeCode, SA_ROW);
            resumed = CoinitApplicationController.resume(started.reference, started.resumeCode);
            addPhotos(started.reference);
            submitted = CoinitApplicationController.submit(started.reference, started.resumeCode, false, ROWS, true);
        }

        Assert.isTrue(Pattern.matches('CI-\\d{4}-\\d{6}', started.reference), started.reference);
        Assert.isTrue(Pattern.matches('[0-9a-f]{64}', started.resumeCode), 'a 256 bit code');
        Assert.areEqual('In progress', afterStart.Application_Status__c);
        Assert.areEqual(2, afterStart.Application_Step__c);
        Assert.areEqual('Savings', afterStart.Application_Account_Type__c);
        Assert.areEqual(ID, afterStart.ID_Number__c);
        Assert.areEqual('+27825550101', afterStart.MobilePhone);
        Assert.isNotNull(afterStart.Application_Saved_At__c);
        Assert.isNull(afterStart.Tax_Declared_At__c);
        Assert.areEqual(EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(started.resumeCode))), afterStart.Resume_Code_Hash__c);

        Assert.isFalse(resumed.submitted);
        Assert.areEqual('Thandi', resumed.firstName);
        Assert.areEqual('journey@example.com', resumed.email);
        Assert.areEqual('+27825550101', resumed.mobile);
        Assert.areEqual('Savings', resumed.accountType);
        Assert.isTrue(resumed.isWhatsApp);
        Assert.isTrue(resumed.whatsAppConsent);
        Assert.areEqual('*********9085', resumed.maskedId);
        Assert.isFalse(JSON.serialize(resumed).contains(ID), 'the full ID number is never returned');
        Assert.areEqual(4, resumed.step);
        Assert.areEqual('12 Example Street', resumed.street);
        Assert.areEqual('Sampleville', resumed.suburb);
        Assert.areEqual('Cape Town', resumed.city);
        Assert.areEqual('Western Cape', resumed.province);
        Assert.areEqual('8001', resumed.postalCode);
        Assert.isTrue(resumed.southAfricanTaxJson.contains('L-ABC123'));

        Assert.areEqual(started.reference, submitted);
        Assert.areEqual(1, applications());
        Lead done = leadFor(started.reference);
        Assert.areEqual('Submitted', done.Application_Status__c);
        Assert.areEqual('South Africa | Tax number: ******1234 (looked up, ref L-ABC123)', done.Tax_Residencies__c);
        Assert.isFalse(done.US_Person__c);
        Assert.isFalse(done.Tax_Review_Required__c);
        Assert.isNotNull(done.Tax_Declared_At__c);
    }

    @IsTest
    static void guestCanSaveAndSubmitAnIdThatFailsTheStricterCheck() {
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            // Impossible date.
            started = CoinitApplicationController.start('Thandi', 'Example', 'loose@example.com', '0825550101', '901332 9999 087', 'Savings', false, false, null, null);
        }
        Assert.areEqual('9013329999087', leadFor(started.reference).ID_Number__c);
        // The simulated register has a record for every ID number, also with month 13 and day 32.
        CoinitIdCheckController.View early = CoinitIdCheckController.getView(leadFor(started.reference).Id);
        Assert.areEqual('Details match the Home Affairs record', early.verdict);
        Assert.areEqual('31 December 1990 (simulated correction)', early.birthDate);
        System.runAs(guestUser()) {
            // Wrong check digit.
            CoinitApplicationController.saveAboutYou(started.reference, started.resumeCode, 'Thandi', 'Example', 'loose@example.com', '0825550101', '9004129999086', 'Savings', false, false);
            giveAddress(started);
            addPhotos(started.reference);
            CoinitApplicationController.submit(started.reference, started.resumeCode, false, ROWS, true);
        }
        Lead done = leadFor(started.reference);
        Assert.areEqual('Submitted', done.Application_Status__c);
        Assert.areEqual('9004129999086', done.ID_Number__c);
        // The simulated register does not test the check digit.
        Assert.areEqual('Details match the Home Affairs record', CoinitIdCheckController.getView(done.Id).verdict);
    }

    @IsTest
    static void wrongCodeReturnsAndChangesNothing() {
        List<String> messages;
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            started = begin('secret@example.com');
            CoinitApplicationController.Started other = begin('other@example.com');
            messages = refusals(started.reference, other.resumeCode);
            messages.addAll(refusals(started.reference, ''));
            messages.addAll(refusals(started.reference, started.resumeCode.toUpperCase()));
            messages.addAll(refusals('CI-2000-000000', started.resumeCode));
            messages.addAll(refusals(null, null));
        }
        Assert.areEqual(25, messages.size());
        Assert.areEqual(1, new Set<String>(messages).size(), 'one identical message for every failure');
        Lead untouched = leadFor(started.reference);
        Assert.areEqual('Thandi', untouched.FirstName);
        Assert.areEqual('In progress', untouched.Application_Status__c);
        Assert.areEqual(2, untouched.Application_Step__c);
        Assert.isNull(untouched.Tax_Declared_At__c);
        Assert.isNull(untouched.Home_Street__c);
    }

    @IsTest
    static void submittedApplicationCannotBeChanged() {
        List<String> messages;
        CoinitApplicationController.Saved resumed;
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            started = begin('done@example.com');
            giveAddress(started);
            addPhotos(started.reference);
            CoinitApplicationController.submit(started.reference, started.resumeCode, false, ROWS, true);
            resumed = CoinitApplicationController.resume(started.reference, started.resumeCode);
            messages = refusals(started.reference, started.resumeCode);
        }
        Assert.isTrue(resumed.submitted);
        Assert.areEqual(started.reference, resumed.reference);
        Assert.isNull(resumed.email, 'nothing but the reference once submitted');
        Assert.isNull(resumed.maskedId);
        Assert.areEqual(4, messages.size(), 'save, address, tax and submit are refused');
        Assert.areEqual('12 Example Street', leadFor(started.reference).Home_Street__c);
        Assert.areEqual('Thandi', leadFor(started.reference).FirstName);
    }

    @IsTest
    static void goingBackKeepsTheIdAndTheConsentTime() {
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            started = begin('back@example.com');
        }
        Lead first = leadFor(started.reference);
        Datetime earlier = System.now().addDays(-2);
        update as system new Lead(Id = first.Id, WhatsApp_Consent_At__c = earlier);
        System.runAs(guestUser()) {
            CoinitApplicationController.saveAboutYou(started.reference, started.resumeCode, 'Thandeka', 'Example', 'back@example.com', '082 555 0101', '', 'Everyday', true, true);
        }
        Lead same = leadFor(started.reference);
        Assert.areEqual('Thandeka', same.FirstName);
        Assert.areEqual('Everyday', same.Application_Account_Type__c);
        Assert.areEqual(ID, same.ID_Number__c, 'a blank ID keeps the stored one');
        Assert.areEqual(earlier.date(), same.WhatsApp_Consent_At__c.date(), 'unchanged consent keeps its time');
        System.runAs(guestUser()) {
            CoinitApplicationController.saveAboutYou(started.reference, started.resumeCode, 'Thandeka', 'Example', 'back@example.com', '082 555 0101', '9201189998086', 'Everyday', true, false);
        }
        Lead withdrawn = leadFor(started.reference);
        Assert.areEqual('9201189998086', withdrawn.ID_Number__c);
        Assert.isFalse(withdrawn.WhatsApp_Consent__c);
        Assert.isNull(withdrawn.WhatsApp_Consent_At__c);
        Assert.isNull(withdrawn.WhatsApp_Consent_Version__c);
        Assert.areEqual(1, applications());
    }

    @IsTest
    static void refusesBadScreenData() {
        Integer rejected = 0;
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            for (List<String> bad : new List<List<String>>{
                new List<String>{ '', 'bad@example.com', '0825550101', ID, 'Savings' },
                new List<String>{ 'T', 'not an email', '0825550101', ID, 'Savings' },
                new List<String>{ 'T', 'bad@example.com', '12345', ID, 'Savings' },
                new List<String>{ 'T', 'bad@example.com', '0825550101', '900412999908', 'Savings' },
                new List<String>{ 'T', 'bad@example.com', '0825550101', '', 'Savings' },
                new List<String>{ 'T', 'bad@example.com', '0825550101', ID, 'Gold' } }) {
                try {
                    CoinitApplicationController.start(bad[0], 'E', bad[1], bad[2], bad[3], bad[4], false, false, null, null);
                } catch (AuraHandledException e) {
                    rejected++;
                }
            }
            started = begin('ok@example.com');
            for (String bad : new List<String>{ null, 'not json', '{}', '{"noTinReason":"B"}', '{"taxNumber":"1234567890"}' }) {
                try {
                    CoinitApplicationController.saveSouthAfricanTax(started.reference, started.resumeCode, bad);
                } catch (AuraHandledException e) {
                    rejected++;
                }
            }
            giveAddress(started);
            for (List<Object> bad : new List<List<Object>>{
                new List<Object>{ null, ROWS, true }, new List<Object>{ false, '[]', true }, new List<Object>{ false, 'x', true },
                new List<Object>{ false, ROWS, false }, new List<Object>{ true, ROWS, true } }) {
                try {
                    addPhotos(started.reference);
                    CoinitApplicationController.submit(started.reference, started.resumeCode, (Boolean) bad[0], (String) bad[1], (Boolean) bad[2]);
                } catch (AuraHandledException e) {
                    rejected++;
                }
            }
        }
        Assert.areEqual(16, rejected);
        Assert.areEqual(1, applications());
        Assert.areEqual('In progress', leadFor(started.reference).Application_Status__c);
    }

    @IsTest
    static void signedInCustomerGetsTheirOwnLatestApplication() {
        CoinitApplicationController.Started guests;
        CoinitApplicationController.Saved none;
        System.runAs(guestUser()) {
            guests = begin('guest@example.com');
            none = CoinitApplicationController.resumeMine();
        }
        Assert.isNull(none, 'guests are never given an application without its code');
        CoinitApplicationController.Started mine;
        CoinitApplicationController.Saved found;
        List<String> oldCode;
        System.runAs(demoCustomer()) {
            Assert.isNull(CoinitApplicationController.resumeMine(), 'not somebody else\'s application');
            mine = begin('customer@example.com');
            found = CoinitApplicationController.resumeMine();
            oldCode = refusals(mine.reference, mine.resumeCode);
            Assert.areEqual('customer@example.com', CoinitApplicationController.resume(found.reference, found.resumeCode).email);
        }
        Assert.areEqual(mine.reference, found.reference);
        Assert.areNotEqual(mine.resumeCode, found.resumeCode, 'the code is rotated');
        Assert.areEqual(5, oldCode.size());
        Assert.areEqual('*********9085', found.maskedId);
        System.runAs(demoCustomer()) {
            CoinitApplicationController.saveAddress(found.reference, found.resumeCode, '3 Example Lane', 'Sampleville', 'Durban', 'KwaZulu-Natal', '4001');
            CoinitApplicationController.Saved withAddress = CoinitApplicationController.resumeMine();
            Assert.areEqual('3 Example Lane', withAddress.street);
            Assert.areEqual('4001', withAddress.postalCode);
            Assert.areEqual(3, withAddress.step);
            addPhotos(withAddress.reference);
            CoinitApplicationController.submit(withAddress.reference, withAddress.resumeCode, false, ROWS, true);
            Assert.isNull(CoinitApplicationController.resumeMine(), 'submitted applications are not resumed');
        }
    }

    @IsTest
    static void guestSavesAndTrimsTheAddress() {
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            started = begin('home@example.com');
            CoinitApplicationController.saveAddress(started.reference, started.resumeCode, '  ' + 'a'.repeat(130), ' ' + 'b'.repeat(90) + ' ',
                'c'.repeat(90), ' Gauteng ', ' 2001 ');
        }
        Lead saved = leadFor(started.reference);
        Assert.areEqual('a'.repeat(120), saved.Home_Street__c);
        Assert.areEqual('b'.repeat(80), saved.Home_Suburb__c);
        Assert.areEqual('c'.repeat(80), saved.Home_City__c);
        Assert.areEqual('Gauteng', saved.Home_Province__c);
        Assert.areEqual('2001', saved.Home_Postal_Code__c);
        Assert.areEqual(3, saved.Application_Step__c);
        Assert.areEqual(1, applications());
    }

    @IsTest
    static void refusesAnIncompleteAddress() {
        Integer rejected = 0;
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            started = begin('partial@example.com');
            for (List<String> bad : new List<List<String>>{
                new List<String>{ '', 'S', 'C', 'Gauteng', '2001' },
                new List<String>{ 'R', '  ', 'C', 'Gauteng', '2001' },
                new List<String>{ 'R', 'S', null, 'Gauteng', '2001' },
                new List<String>{ 'R', 'S', 'C', '', '2001' },
                new List<String>{ 'R', 'S', 'C', 'Atlantis', '2001' },
                new List<String>{ 'R', 'S', 'C', 'gauteng', '2001' },
                new List<String>{ 'R', 'S', 'C', 'Gauteng', null },
                new List<String>{ 'R', 'S', 'C', 'Gauteng', '201' },
                new List<String>{ 'R', 'S', 'C', 'Gauteng', '20011' },
                new List<String>{ 'R', 'S', 'C', 'Gauteng', '20A1' } }) {
                try {
                    CoinitApplicationController.saveAddress(started.reference, started.resumeCode, bad[0], bad[1], bad[2], bad[3], bad[4]);
                } catch (AuraHandledException e) {
                    rejected++;
                }
            }
        }
        Assert.areEqual(10, rejected);
        Lead untouched = leadFor(started.reference);
        Assert.isNull(untouched.Home_Street__c);
        Assert.areEqual(2, untouched.Application_Step__c);
    }

    @IsTest
    static void submitNeedsTheAddress() {
        String refused;
        CoinitApplicationController.Started started;
        System.runAs(guestUser()) {
            started = begin('noaddress@example.com');
            try {
                addPhotos(started.reference);
                CoinitApplicationController.submit(started.reference, started.resumeCode, false, ROWS, true);
            } catch (AuraHandledException e) {
                refused = e.getMessage();
            }
        }
        Assert.areEqual('Please complete your address.', refused);
        Assert.areEqual('In progress', leadFor(started.reference).Application_Status__c);
    }

    @IsTest
    static void applicationWithoutAnAddressOpensAtScreenTwo() {
        CoinitApplicationController.Started started;
        CoinitApplicationController.Saved resumed;
        System.runAs(guestUser()) {
            started = begin('older@example.com');
            CoinitApplicationController.saveSouthAfricanTax(started.reference, started.resumeCode, SA_ROW);
            resumed = CoinitApplicationController.resume(started.reference, started.resumeCode);
        }
        Assert.areEqual(4, leadFor(started.reference).Application_Step__c);
        Assert.areEqual(2, resumed.step);
        Assert.isNull(resumed.street);
    }

    @IsTest
    static void waitingListLeadIsNotAnApplication() {
        System.runAs(guestUser()) {
            CoinitBankController.joinWaitingList('Jo Example', 'wait@example.com');
        }
        Assert.areEqual(0, applications());
    }

    private static final String US_ROW = '{"country":"usa","taxNumber":"******5678 (looked up, ref L-US0001)"}';
    private static final String UK_ROW = '{"country":" United Kingdom ","noTinReason":"B","explanation":"Not issued yet"}';

    private static CoinitApplicationController.Started beginToForeign(String email) {
        CoinitApplicationController.Started started = begin(email);
        giveAddress(started);
        CoinitApplicationController.saveSouthAfricanTax(started.reference, started.resumeCode, SA_ROW);
        return started;
    }

    private static String refusal(CoinitApplicationController.Started a, String code, Boolean usPerson, String rows) {
        try {
            CoinitApplicationController.saveForeignTax(a.reference, code, usPerson, rows);
            return null;
        } catch (AuraHandledException e) {
            return e.getMessage();
        }
    }

    private static Map<String, Object> answersOn(String reference) {
        return (Map<String, Object>) JSON.deserializeUntyped(leadFor(reference).Application_Answers__c);
    }

    @IsTest
    static void foreignTaxIsSavedAndComesBackOnResume() {
        CoinitApplicationController.Started a;
        CoinitApplicationController.Saved resumed;
        System.runAs(guestUser()) {
            a = beginToForeign('foreign@example.com');
            CoinitApplicationController.saveForeignTax(a.reference, a.resumeCode, true, '[' + US_ROW + ',' + UK_ROW + ']');
            resumed = CoinitApplicationController.resume(a.reference, a.resumeCode);
        }
        Assert.areEqual(5, resumed.step);
        Assert.areEqual(true, resumed.usPerson);
        List<Object> others = (List<Object>) JSON.deserializeUntyped(resumed.otherTaxJson);
        Assert.areEqual(2, others.size());
        Map<String, Object> us = (Map<String, Object>) others[0];
        Map<String, Object> uk = (Map<String, Object>) others[1];
        Assert.areEqual('United States', us.get('country'));
        Assert.areEqual('******5678 (looked up, ref L-US0001)', us.get('taxNumber'));
        Assert.areEqual('United Kingdom', uk.get('country'));
        Assert.areEqual('B', uk.get('noTinReason'));
        Assert.areEqual('Not issued yet', uk.get('explanation'));
        Assert.isTrue(resumed.southAfricanTaxJson.contains('L-ABC123'));
        Assert.areEqual(5, leadFor(a.reference).Application_Step__c);
        Assert.isNull(leadFor(a.reference).Tax_Declared_At__c, 'nothing is declared yet');
    }

    @IsTest
    static void noForeignTaxIsAnEmptyList() {
        CoinitApplicationController.Started a;
        CoinitApplicationController.Saved before;
        CoinitApplicationController.Saved resumed;
        System.runAs(guestUser()) {
            a = beginToForeign('local@example.com');
            before = CoinitApplicationController.resume(a.reference, a.resumeCode);
            CoinitApplicationController.saveForeignTax(a.reference, a.resumeCode, false, '[]');
            resumed = CoinitApplicationController.resume(a.reference, a.resumeCode);
        }
        Assert.isNull(before.usPerson);
        Assert.areEqual(5, resumed.step);
        Assert.areEqual(false, resumed.usPerson);
        Assert.areEqual('[]', resumed.otherTaxJson);
    }

    @IsTest
    static void savingEarlierScreensAgainKeepsTheStepAndTheForeignRows() {
        CoinitApplicationController.Started a;
        CoinitApplicationController.Saved resumed;
        System.runAs(guestUser()) {
            a = beginToForeign('again@example.com');
            CoinitApplicationController.saveForeignTax(a.reference, a.resumeCode, false, '[' + UK_ROW + ']');
            CoinitApplicationController.saveAboutYou(a.reference, a.resumeCode, 'Thandi', 'Example', 'again@example.com', '0825550101', '', 'Everyday', false, false);
            giveAddress(a);
            CoinitApplicationController.saveSouthAfricanTax(a.reference, a.resumeCode, '{"noTinReason":"A"}');
            resumed = CoinitApplicationController.resume(a.reference, a.resumeCode);
        }
        Assert.areEqual(5, resumed.step);
        Assert.areEqual(false, resumed.usPerson);
        Assert.isTrue(resumed.otherTaxJson.contains('United Kingdom'));
        Map<String, Object> answers = answersOn(a.reference);
        Assert.areEqual('A', answers.get('noTinReason'));
        Assert.isFalse(answers.containsKey('taxNumber'), 'the earlier South African number is gone');
    }

    @IsTest
    static void refusesBadForeignTax() {
        CoinitApplicationController.Started a;
        CoinitApplicationController.Started early;
        List<String> messages = new List<String>();
        String row = '{"country":"C{0}","noTinReason":"A"}';
        List<String> many = new List<String>();
        for (Integer i = 0; i < 5; i++) {
            many.add(row.replace('{0}', String.valueOf(i)));
        }
        System.runAs(guestUser()) {
            early = begin('early@example.com');
            messages.add(refusal(early, early.resumeCode, false, '[]'));
            a = beginToForeign('refused@example.com');
            messages.add(refusal(a, 'f'.repeat(64), false, '[]'));
            messages.add(refusal(a, a.resumeCode, null, '[]'));
            for (String bad : new List<String>{ null, '', 'null', 'not json', '[null]',
                '[{"country":"south africa","noTinReason":"A"}]',
                '[{"country":"","noTinReason":"A"}]',
                '[{"country":"Kenya"}]',
                '[{"country":"Kenya","noTinReason":"B"}]',
                '[{"country":"Kenya","taxNumber":"1234567890"}]',
                '[{"country":"Kenya","noTinReason":"A"},{"country":"KENYA","noTinReason":"A"}]',
                '[' + US_ROW + ']',
                '[' + String.join(many, ',') + ']' }) {
                messages.add(refusal(a, a.resumeCode, false, bad));
            }
            messages.add(refusal(a, a.resumeCode, true, '[]'));
            messages.add(refusal(a, a.resumeCode, true, '[{"country":"US","noTinReason":"A"}]'));
        }
        for (Integer i = 0; i < messages.size(); i++) {
            Assert.isNotNull(messages[i], 'case ' + i + ' should be refused');
        }
        Assert.areEqual(18, messages.size());
        Assert.areEqual(4, leadFor(a.reference).Application_Step__c);
        Assert.isFalse(answersOn(a.reference).containsKey('usPerson'));
        Assert.areEqual(2, leadFor(early.reference).Application_Step__c);
        // Four other countries and South Africa are the most.
        many.remove(4);
        System.runAs(guestUser()) {
            Assert.isNull(refusal(a, a.resumeCode, false, '[' + String.join(many, ',') + ']'));
        }
    }

    @IsTest
    static void aReviewWithoutForeignAnswersOpensAtScreenFour() {
        CoinitApplicationController.Started a;
        CoinitApplicationController.Saved resumed;
        System.runAs(guestUser()) {
            a = beginToForeign('unsaved@example.com');
        }
        update as system new Lead(Id = leadFor(a.reference).Id, Application_Step__c = 5);
        System.runAs(guestUser()) {
            resumed = CoinitApplicationController.resume(a.reference, a.resumeCode);
        }
        Assert.areEqual(4, resumed.step);
        Assert.isNull(resumed.usPerson);
    }

    @IsTest
    static void submitFromTheReviewKeepsOneLead() {
        CoinitApplicationController.Started a;
        String submitted;
        Boolean refused = false;
        System.runAs(guestUser()) {
            a = beginToForeign('single@example.com');
            CoinitApplicationController.saveForeignTax(a.reference, a.resumeCode, false, '[]');
            addPhotos(a.reference);
            submitted = CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
        }
        Lead first = leadFor(a.reference);
        System.runAs(guestUser()) {
            try {
                addPhotos(a.reference);
                CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
            } catch (AuraHandledException e) {
                refused = true;
            }
        }
        Assert.areEqual(a.reference, submitted);
        Assert.isTrue(refused);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Application_Ref__c = :a.reference WITH SYSTEM_MODE]);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Email = 'single@example.com' WITH SYSTEM_MODE]);
        Lead second = leadFor(a.reference);
        Assert.areEqual('Submitted', second.Application_Status__c);
        Assert.areEqual(first.Tax_Declared_At__c, second.Tax_Declared_At__c);
        Assert.areEqual(first.Application_Saved_At__c, second.Application_Saved_At__c);
    }

    private static List<ApplicationForm> formsFor(Id leadId) {
        return [SELECT Id, OwnerId, Owner.Type, Stage, UsageType, SubmissionDate, Title, Application_Ref__c FROM ApplicationForm WHERE LeadId = :leadId WITH SYSTEM_MODE];
    }

    private static void makeProducts() {
        insert as system new List<Product2>{
            new Product2(Name = 'Retail Checking Account', IsActive = true),
            new Product2(Name = 'Retail Savings Account', IsActive = true)
        };
    }

    private static CoinitApplicationController.Started submitAsGuest(String email, String accountType, String idNumber) {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = CoinitApplicationController.start('Thandi', 'Example', email, '082 555 0101', idNumber, accountType, true, true, null, null);
            giveAddress(a);
            addPhotos(a.reference);
            CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
        }
        return a;
    }

    private static String channelStored(String channel, String email) {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = CoinitApplicationController.start('Thandi', 'Example', email, '082 555 0101', ID, 'Savings', false, false, channel, null);
        }
        return [SELECT Source_Channel__c FROM Lead WHERE Application_Ref__c = :a.reference WITH SYSTEM_MODE].Source_Channel__c;
    }

    // PRD 6: the channel link parameter, as a guest.
    @IsTest
    static void knownChannelIsStoredWhateverTheLetterCase() {
        Assert.areEqual('Email', channelStored('email', 'ch1@example.com'));
        Assert.areEqual('SMS', channelStored(' SMS ', 'ch2@example.com'));
        Assert.areEqual('Agent network', channelStored('AGENT NETWORK', 'ch3@example.com'));
        Assert.areEqual('Influencer', channelStored('Influencer', 'ch4@example.com'));
    }

    @IsTest
    static void unknownOrMissingChannelBecomesWebWithoutError() {
        Assert.areEqual('Web', channelStored(null, 'ch5@example.com'));
        Assert.areEqual('Web', channelStored('', 'ch6@example.com'));
        Assert.areEqual('Web', channelStored('<script>', 'ch7@example.com'));
        Assert.areEqual('Web', channelStored('Billboard', 'ch8@example.com'));
    }

    @IsTest
    static void startStampsTheStartDay() {
        CoinitApplicationController.Started a = begin('ch9@example.com');
        Assert.areEqual(Date.today(), [SELECT Started_On__c FROM Lead WHERE Application_Ref__c = :a.reference WITH SYSTEM_MODE].Started_On__c);
    }

    // A date is stamped in the running user's day. Two users 26 hours apart in time zone are never on the
    // same day, so this test crosses a date line at every hour it runs (it cannot depend on the clock).
    private static User userInZone(String zone, String alias) {
        User u;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            u = new User(Username = alias + '.' + System.now().getTime() + '@example.com.coinit', LastName = alias, Alias = alias,
                Email = alias + '@example.com', TimeZoneSidKey = zone, LocaleSidKey = 'en_US', EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US', ProfileId = [SELECT ProfileId FROM User WHERE Id = :UserInfo.getUserId()].ProfileId);
            insert u;
        }
        return u;
    }

    private static Date startedOnAs(User u, String email, Date[] userToday) {
        CoinitApplicationController.Started a;
        System.runAs(u) {
            a = begin(email);
            userToday.add(Date.today());
        }
        return [SELECT Started_On__c FROM Lead WHERE Application_Ref__c = :a.reference WITH SYSTEM_MODE].Started_On__c;
    }

    @IsTest
    static void startStampsTheUsersOwnDayAcrossTheDateLine() {
        User east = userInZone('Pacific/Kiritimati', 'zeast');
        User west = userInZone('Etc/GMT+12', 'zwest');
        Date[] eastToday = new Date[0];
        Date[] westToday = new Date[0];
        Date eastStamped = startedOnAs(east, 'zeast@example.com', eastToday);
        Date westStamped = startedOnAs(west, 'zwest@example.com', westToday);
        Assert.areEqual(eastToday[0], eastStamped, 'stamped in the east user day');
        Assert.areEqual(westToday[0], westStamped, 'stamped in the west user day');
        Assert.areNotEqual(eastStamped, westStamped, 'the two users are on different days at any hour');
    }

    // R1: the record-triggered flow CoinIT Create Application Form makes the form and its records.
    @IsTest
    static void guestSubmitCreatesExactlyOneApplicationFormWithItsRecords() {
        makeProducts();
        CoinitApplicationController.Started a = submitAsGuest('form@example.com', 'Savings', ID);
        Lead done = [SELECT Id, Status, Application_Status__c, Application_Form_Error__c FROM Lead WHERE Application_Ref__c = :a.reference WITH SYSTEM_MODE];
        Assert.areEqual('Submitted', done.Status);
        Assert.areEqual('Submitted', done.Application_Status__c);
        Assert.isNull(done.Application_Form_Error__c);
        List<ApplicationForm> forms = formsFor(done.Id);
        Assert.areEqual(1, forms.size());
        Assert.areEqual('Submitted', forms[0].Stage);
        Assert.areEqual('DepositOrigination', forms[0].UsageType);
        Assert.areEqual(guestToday(), forms[0].SubmissionDate, 'the flow stamps the guest user day, not the admin day');
        Assert.isTrue(forms[0].Title.contains(a.reference), forms[0].Title);
        Assert.areEqual(a.reference, forms[0].Application_Ref__c);
        Assert.areNotEqual(guestUser().Id, forms[0].OwnerId, 'a guest never owns the form');

        List<ApplicationFormProduct> lines = [SELECT Product.Name, ApplicantVisibleStatus FROM ApplicationFormProduct WHERE ApplicationFormId = :forms[0].Id WITH SYSTEM_MODE];
        Assert.areEqual(1, lines.size());
        Assert.areEqual('Retail Savings Account', lines[0].Product.Name);
        Assert.areEqual('Submitted', lines[0].ApplicantVisibleStatus);

        List<PartyProfile> parties = [SELECT Id, Name, PrimaryEmail, PrimaryPhone, DateOfBirth, Type FROM PartyProfile WHERE LeadId = :done.Id WITH SYSTEM_MODE];
        Assert.areEqual(1, parties.size());
        Assert.areEqual('Thandi Example', parties[0].Name);
        Assert.areEqual('form@example.com', parties[0].PrimaryEmail);
        Assert.isNotNull(parties[0].PrimaryPhone);
        Assert.areEqual(Date.newInstance(1990, 4, 12), parties[0].DateOfBirth);

        List<PartyIdentityVerification> ids = [SELECT Name FROM PartyIdentityVerification WHERE PartyProfileId = :parties[0].Id WITH SYSTEM_MODE];
        List<PartyScreeningSummary> screens = [SELECT Name FROM PartyScreeningSummary WHERE PartyProfileId = :parties[0].Id WITH SYSTEM_MODE];
        List<PartyProfileRisk> risks = [SELECT Name FROM PartyProfileRisk WHERE PartyProfileId = :parties[0].Id WITH SYSTEM_MODE];
        Assert.areEqual(1, ids.size());
        Assert.areEqual(1, screens.size());
        Assert.areEqual(1, risks.size());
        Assert.isTrue(ids[0].Name.contains('(sample)') && screens[0].Name.contains('(sample)') && risks[0].Name.contains('(sample)'));
    }

    @IsTest
    static void everydayAccountGetsTheCheckingProduct() {
        makeProducts();
        CoinitApplicationController.Started a = submitAsGuest('everyday@example.com', 'Everyday', ID);
        Id leadId = leadFor(a.reference).Id;
        List<ApplicationFormProduct> lines = [SELECT Product.Name FROM ApplicationFormProduct WHERE ApplicationForm.LeadId = :leadId WITH SYSTEM_MODE];
        Assert.areEqual(1, lines.size());
        Assert.areEqual('Retail Checking Account', lines[0].Product.Name);
    }

    @IsTest
    static void signedInCustomerSubmitCreatesOneApplicationForm() {
        CoinitApplicationController.Started a;
        System.runAs(demoCustomer()) {
            a = begin('customerform@example.com');
            giveAddress(a);
            addPhotos(a.reference);
            CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
        }
        Assert.areEqual(1, formsFor(leadFor(a.reference).Id).size());
    }

    @IsTest
    static void aLeadThatIsInProgressGetsNoForm() {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = begin('progress@example.com');
            giveAddress(a);
        }
        Id leadId = leadFor(a.reference).Id;
        Assert.areEqual(0, formsFor(leadId).size());
        update as system new Lead(Id = leadId, Description = 'saved again');
        Assert.areEqual(0, formsFor(leadId).size());
        Assert.areEqual(0, [SELECT COUNT() FROM PartyProfile WHERE LeadId = :leadId WITH SYSTEM_MODE]);
    }

    @IsTest
    static void savingTheSameLeadAgainNeverMakesASecondForm() {
        CoinitApplicationController.Started a = submitAsGuest('again@example.com', 'Savings', ID);
        Id leadId = leadFor(a.reference).Id;
        Boolean refused = false;
        System.runAs(guestUser()) {
            try {
                addPhotos(a.reference);
                CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
            } catch (AuraHandledException e) {
                refused = true;
            }
        }
        Assert.isTrue(refused);
        update as system new Lead(Id = leadId, Description = 'saved again');
        // Even when the status is set to Submitted afresh, the form already there is kept.
        update as system new Lead(Id = leadId, Application_Status__c = 'Under review');
        update as system new Lead(Id = leadId, Application_Status__c = 'Submitted');
        Assert.areEqual(1, formsFor(leadId).size());
        Assert.areEqual(1, [SELECT COUNT() FROM PartyProfile WHERE LeadId = :leadId WITH SYSTEM_MODE]);
        Assert.areEqual(1, [SELECT COUNT() FROM ApplicationFormProduct WHERE ApplicationForm.LeadId = :leadId WITH SYSTEM_MODE]);
    }

    @IsTest
    static void aFormThatIsAlreadyThereIsNotDuplicated() {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = begin('already@example.com');
            giveAddress(a);
        }
        Id leadId = leadFor(a.reference).Id;
        insert as system new ApplicationForm(LeadId = leadId, UsageType = 'DepositOrigination');
        System.runAs(guestUser()) {
            addPhotos(a.reference);
            CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
        }
        Assert.areEqual(1, formsFor(leadId).size());
        Assert.areEqual('Submitted', leadFor(a.reference).Application_Status__c);
    }

    @IsTest
    static void dateOfBirthIsLeftEmptyWhenTheIdNumberIsNotADate() {
        // Any 13 digits are accepted. Month 34 is not a date.
        CoinitApplicationController.Started a = submitAsGuest('nodob@example.com', 'Savings', '1234567890123');
        Id leadId = leadFor(a.reference).Id;
        List<PartyProfile> parties = [SELECT DateOfBirth FROM PartyProfile WHERE LeadId = :leadId WITH SYSTEM_MODE];
        Assert.areEqual(1, parties.size());
        Assert.isNull(parties[0].DateOfBirth);
        Assert.areEqual(1, formsFor(leadId).size());
    }

    // R1 scenario: creation fails. Here the Lead owner is inactive, so the form cannot be owned by them.
    @IsTest
    static void whenTheFormCannotBeMadeTheSubmissionStillSucceedsAndIsLogged() {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = begin('fails@example.com');
            giveAddress(a);
        }
        Id leadId = leadFor(a.reference).Id;
        User owner;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            owner = new User(
                Username = 'inactive.owner.' + System.now().getTime() + '@example.com.coinit',
                LastName = 'Inactive', Alias = 'inact', Email = 'inactive.owner@example.com',
                TimeZoneSidKey = 'Africa/Johannesburg', LocaleSidKey = 'en_US', EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US',
                ProfileId = [SELECT ProfileId FROM User WHERE Id = :UserInfo.getUserId()].ProfileId);
            insert owner;
        }
        update as system new Lead(Id = leadId, OwnerId = owner.Id);
        System.runAs(new User(Id = UserInfo.getUserId())) {
            owner.IsActive = false;
            update owner;
        }
        System.runAs(guestUser()) {
            addPhotos(a.reference);
            CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
        }
        Lead done = [SELECT Status, Application_Status__c, Application_Form_Error__c FROM Lead WHERE Id = :leadId WITH SYSTEM_MODE];
        Assert.areEqual('Submitted', done.Application_Status__c);
        Assert.areEqual('Submitted', done.Status);
        Assert.isNotNull(done.Application_Form_Error__c, 'the failure is logged on the Lead');
        Assert.isTrue(done.Application_Form_Error__c.startsWith('Application form not made'), done.Application_Form_Error__c);
        Assert.isFalse(done.Application_Form_Error__c.contains(ID), 'no ID number in the log');
        Assert.areEqual(0, formsFor(leadId).size());
    }

    private static void completeAllScreens(CoinitApplicationController.Started a) {
        giveAddress(a);
        CoinitApplicationController.saveSouthAfricanTax(a.reference, a.resumeCode, SA_ROW);
        CoinitApplicationController.saveForeignTax(a.reference, a.resumeCode, false, '[]');
    }

    @IsTest
    static void submitIsRefusedOnTheServerWithoutBothPhotos() {
        CoinitApplicationController.Started a;
        List<String> messages = new List<String>();
        System.runAs(guestUser()) {
            a = begin('nophoto@example.com');
            completeAllScreens(a);
            List<List<String>> have = new List<List<String>>{ new List<String>(), new List<String>{ 'ID document' }, new List<String>{ 'Proof of address' } };
            for (List<String> photos : have) {
                new Sys().setPhotos(a.reference, photos);
                try {
                    CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
                    Assert.fail('should be refused');
                } catch (AuraHandledException e) {
                    messages.add(e.getMessage());
                }
            }
        }
        Assert.areEqual('Please add your ID photo and your proof of address before you submit.', messages[0]);
        Assert.areEqual('Please add your proof of address before you submit.', messages[1]);
        Assert.areEqual('Please add your ID photo before you submit.', messages[2]);
        Assert.areEqual('In progress', leadFor(a.reference).Application_Status__c);
        System.runAs(guestUser()) {
            new Sys().setPhotos(a.reference, new List<String>{ 'ID document', 'Proof of address' });
            Assert.areEqual(a.reference, CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true));
        }
    }

    @IsTest
    static void aRepeatedStartWithTheSameKeyMakesOneApplication() {
        String key = 'abcdef0123456789abcdef0123456789';
        Integer before = applications();
        CoinitApplicationController.Started first;
        CoinitApplicationController.Started second;
        System.runAs(guestUser()) {
            first = CoinitApplicationController.start('Thandi', 'Example', 'key@example.com', '082 555 0101', ID, 'Savings', false, false, null, key);
            // The reply was lost; the page sends it again, with a changed name.
            second = CoinitApplicationController.start('Thandi', 'Changed', 'key@example.com', '082 555 0101', '', 'Savings', false, false, null, key);
            Assert.areEqual(first.reference, second.reference);
            Assert.areEqual(first.resumeCode, second.resumeCode);
            // The code still opens it.
            Assert.areEqual('Changed', CoinitApplicationController.resume(first.reference, first.resumeCode).lastName);
        }
        Assert.areEqual(before + 1, applications());
        Lead l = leadFor(first.reference);
        Assert.areNotEqual(key, l.Resume_Code_Hash__c);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Start_Key_Hash__c != null AND Start_Key_Hash__c != :key WITH SYSTEM_MODE]);
        // A different key, or none or a bad one, is a new application.
        System.runAs(guestUser()) {
            CoinitApplicationController.start('Thandi', 'Example', 'key@example.com', '082 555 0101', ID, 'Savings', false, false, null, 'fedcba9876543210fedcba9876543210');
            CoinitApplicationController.start('Thandi', 'Example', 'key@example.com', '082 555 0101', ID, 'Savings', false, false, null, 'not a key');
            CoinitApplicationController.start('Thandi', 'Example', 'key@example.com', '082 555 0101', ID, 'Savings', false, false, null, null);
        }
        Assert.areEqual(before + 4, applications());
    }

    @IsTest
    static void aRepeatedStartIsRefusedOnceTheApplicationIsSubmitted() {
        String key = '00112233445566778899aabbccddeeff';
        CoinitApplicationController.Started first;
        System.runAs(guestUser()) {
            first = CoinitApplicationController.start('Thandi', 'Example', 'key2@example.com', '082 555 0101', ID, 'Savings', false, false, null, key);
            completeAllScreens(first);
            addPhotos(first.reference);
            CoinitApplicationController.submit(first.reference, first.resumeCode, false, ROWS, true);
            try {
                CoinitApplicationController.start('Thandi', 'Example', 'key2@example.com', '082 555 0101', ID, 'Savings', false, false, null, key);
                Assert.fail('should be refused');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage());
            }
        }
    }

    @IsTest
    static void resumeIsPausedAfterFiveWrongCodesForOneApplication() {
        CoinitApplicationController.Started a;
        CoinitApplicationController.Started other;
        System.runAs(guestUser()) {
            a = begin('limit@example.com');
            other = begin('other@example.com');
            for (Integer i = 1; i <= CoinitApplicationController.MAX_FAILS; i++) {
                CoinitApplicationController.Saved bad = CoinitApplicationController.resume(a.reference, 'wrong' + i);
                Assert.isNotNull(bad.problem);
                Assert.isNull(bad.reference);
            }
            // The right code is refused too while the pause lasts, with a different plain message.
            CoinitApplicationController.Saved paused = CoinitApplicationController.resume(a.reference, a.resumeCode);
            Assert.isTrue(paused.problem.contains('15 minutes'));
            Assert.isNull(paused.reference);
            // Another application is not affected.
            Assert.areEqual(other.reference, CoinitApplicationController.resume(other.reference, other.resumeCode).reference);
        }
        // The pause ends 15 minutes after the last wrong code.
        Lead l = leadFor(a.reference);
        update as system new Lead(Id = l.Id, Resume_Fail_At__c = System.now().addMinutes(-CoinitApplicationController.PAUSE_MINUTES - 1));
        System.runAs(guestUser()) {
            Assert.areEqual(a.reference, CoinitApplicationController.resume(a.reference, a.resumeCode).reference);
            // A good open starts the count again.
            for (Integer i = 1; i < CoinitApplicationController.MAX_FAILS; i++) {
                CoinitApplicationController.resume(a.reference, 'wrong' + i);
            }
            Assert.areEqual(a.reference, CoinitApplicationController.resume(a.reference, a.resumeCode).reference);
        }
        Assert.areEqual(0, [SELECT Resume_Fail_Count__c FROM Lead WHERE Application_Ref__c = :a.reference WITH SYSTEM_MODE].Resume_Fail_Count__c);
    }

    @IsTest
    static void oldWrongCodesDoNotCountAfterThePause() {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = begin('old@example.com');
            CoinitApplicationController.resume(a.reference, 'wrong');
        }
        update as system new Lead(Id = leadFor(a.reference).Id, Resume_Fail_Count__c = 4, Resume_Fail_At__c = System.now().addMinutes(-60));
        System.runAs(guestUser()) {
            CoinitApplicationController.resume(a.reference, 'wrong');
            Assert.areEqual(a.reference, CoinitApplicationController.resume(a.reference, a.resumeCode).reference);
        }
    }

    @IsTest
    static void aBadReferenceGivesAPlainProblemAndNoError() {
        System.runAs(guestUser()) {
            Assert.isNotNull(CoinitApplicationController.resume('CI-2000-000000', 'x').problem);
            Assert.isNotNull(CoinitApplicationController.resume(null, null).problem);
        }
    }

    // --- Possible duplicate (owner decision 2026-12-12): flag, never block, never tell the customer ---

    private static Lead flagOf(String reference) {
        return [SELECT Id, Possible_Duplicate__c, Duplicate_Of__c FROM Lead WHERE Application_Ref__c = :reference WITH SYSTEM_MODE];
    }

    private static CoinitApplicationController.Started startAsGuest(String email) {
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = begin(email);
        }
        return a;
    }

    @IsTest
    static void aRepeatedEmailInOtherLetterCaseIsFlaggedAsAGuest() {
        CoinitApplicationController.Started first = startAsGuest('Same.Person@Example.com');
        CoinitApplicationController.Started second = startAsGuest('same.person@EXAMPLE.COM');
        Assert.areNotEqual(first.reference, second.reference, 'a separate application, not blocked');
        Lead flagged = flagOf(second.reference);
        Assert.isTrue(flagged.Possible_Duplicate__c);
        Assert.areEqual(first.reference, flagged.Duplicate_Of__c);
        Assert.isFalse(flagOf(first.reference).Possible_Duplicate__c, 'the first is not flagged');
        Assert.isNull(flagOf(first.reference).Duplicate_Of__c);
    }

    @IsTest
    static void aUniqueEmailIsNotFlagged() {
        startAsGuest('someone.else@example.com');
        CoinitApplicationController.Started b = startAsGuest('unique.person@example.com');
        Assert.isFalse(flagOf(b.reference).Possible_Duplicate__c);
        Assert.isNull(flagOf(b.reference).Duplicate_Of__c);
    }

    @IsTest
    static void changingTheEmailSetsAndClearsTheFlag() {
        CoinitApplicationController.Started first = startAsGuest('dup.clear@example.com');
        CoinitApplicationController.Started second = startAsGuest('dup.clear@example.com');
        Assert.isTrue(flagOf(second.reference).Possible_Duplicate__c);
        System.runAs(guestUser()) {
            CoinitApplicationController.saveAboutYou(second.reference, second.resumeCode, 'Thandi', 'Example', 'now.different@example.com', '082 555 0101', null, 'Savings', true, true);
        }
        Assert.isFalse(flagOf(second.reference).Possible_Duplicate__c, 'cleared when no longer a duplicate');
        Assert.isNull(flagOf(second.reference).Duplicate_Of__c);
        System.runAs(guestUser()) {
            CoinitApplicationController.saveAboutYou(second.reference, second.resumeCode, 'Thandi', 'Example', 'DUP.CLEAR@example.com', '082 555 0101', null, 'Savings', true, true);
        }
        Assert.areEqual(first.reference, flagOf(second.reference).Duplicate_Of__c);
    }

    @IsTest
    static void theOldestMatchIsNamedAndBlankReferencesAreIgnored() {
        insert as system new Lead(FirstName = 'No', LastName = 'Ref', Company = 'C', Email = 'oldest@example.com');
        CoinitApplicationController.Started first = startAsGuest('oldest@example.com');
        startAsGuest('oldest@example.com');
        CoinitApplicationController.Started third = startAsGuest('oldest@example.com');
        Assert.areEqual(first.reference, flagOf(third.reference).Duplicate_Of__c);
    }

    @IsTest
    static void aFlaggedApplicationStillSubmitsAndGetsAFormWithTheFlag() {
        makeProducts();
        CoinitApplicationController.Started first = submitAsGuest('twice@example.com', 'Savings', ID);
        CoinitApplicationController.Started second = submitAsGuest('TWICE@example.com', 'Savings', ID);
        Lead l = flagOf(second.reference);
        Assert.isTrue(l.Possible_Duplicate__c);
        Assert.areEqual(first.reference, l.Duplicate_Of__c);
        Assert.areEqual('Submitted', [SELECT Application_Status__c FROM Lead WHERE Id = :l.Id WITH SYSTEM_MODE].Application_Status__c);
        Assert.areEqual(1, formsFor(l.Id).size(), 'not blocked, one form');
        Assert.isFalse(flagOf(first.reference).Possible_Duplicate__c);
    }

    @IsTest
    static void aDuplicateThatAppearsAfterTheStartIsFlaggedAtSubmit() {
        makeProducts();
        CoinitApplicationController.Started a;
        System.runAs(guestUser()) {
            a = begin('late.dup@example.com');
        }
        // Another application with the same email appears, made by someone else, after this one started.
        insert as system new Lead(FirstName = 'Other', LastName = 'Person', Company = 'C', Email = 'LATE.dup@example.com', Application_Ref__c = 'CI-2026-555001');
        System.runAs(guestUser()) {
            giveAddress(a);
            addPhotos(a.reference);
            CoinitApplicationController.submit(a.reference, a.resumeCode, false, ROWS, true);
        }
        Assert.areEqual('CI-2026-555001', flagOf(a.reference).Duplicate_Of__c);
    }

    @IsTest
    static void whatTheCustomerSeesIsTheSameWhetherOrNotItIsAFlaggedDuplicate() {
        CoinitApplicationController.Started first = startAsGuest('same.view@example.com');
        CoinitApplicationController.Started second = startAsGuest('same.view@example.com');
        System.runAs(guestUser()) {
            CoinitApplicationController.Saved s = CoinitApplicationController.resume(second.reference, second.resumeCode);
            Assert.isNull(s.problem);
            Assert.areEqual('same.view@example.com', s.email);
            Assert.isTrue(String.isNotBlank(second.reference) && String.isNotBlank(second.resumeCode));
        }
        Assert.isNotNull(first.reference);
    }
}
