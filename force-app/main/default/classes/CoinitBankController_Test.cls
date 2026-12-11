@IsTest
private class CoinitBankController_Test {
    private static CoinitBankController.TaxResidency residency(String country, String taxNumber, String reason) {
        CoinitBankController.TaxResidency r = new CoinitBankController.TaxResidency();
        r.country = country;
        r.taxNumber = taxNumber;
        r.noTinReason = reason;
        return r;
    }

    private static void apply(String email, Boolean usPerson, List<CoinitBankController.TaxResidency> residencies, Boolean declared) {
        CoinitBankController.submitApplication('Thandi', 'Example', email, 'Savings', usPerson, residencies, declared);
    }

    // Applications are made as the site guest, so these tests need the site to exist.
    private static User guestUser() {
        return [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User' WITH SYSTEM_MODE];
    }

    @IsTest
    static void savesALocalApplication() {
        System.runAs(guestUser()) {
            apply('thandi@example.com', false, new List<CoinitBankController.TaxResidency>{ residency('South Africa', 'DEMO-0001', null) }, true);
        }
        Lead saved = [SELECT US_Person__c, Tax_Review_Required__c, Tax_Residencies__c, Tax_Declared_At__c, Tax_Declaration_Version__c
                      FROM Lead WHERE Email = 'thandi@example.com' WITH SYSTEM_MODE];
        Assert.isFalse(saved.US_Person__c);
        Assert.isFalse(saved.Tax_Review_Required__c);
        Assert.areEqual('South Africa | Tax number: DEMO-0001', saved.Tax_Residencies__c);
        Assert.isNotNull(saved.Tax_Declared_At__c);
        Assert.areEqual(CoinitBankController.DECLARATION_VERSION, saved.Tax_Declaration_Version__c);
    }

    @IsTest
    static void flagsUsAndForeignResidencyForReview() {
        System.runAs(guestUser()) {
            apply('us@example.com', true, new List<CoinitBankController.TaxResidency>{ residency('USA', 'DEMO-US', null) }, true);
            apply('abroad@example.com', false, new List<CoinitBankController.TaxResidency>{ residency('Kenya', null, 'A') }, true);
        }
        Assert.areEqual(2, [SELECT COUNT() FROM Lead WHERE Tax_Review_Required__c = true AND Email IN ('us@example.com', 'abroad@example.com') WITH SYSTEM_MODE]);
    }

    @IsTest
    static void rejectsIncompleteDeclarations() {
        List<CoinitBankController.TaxResidency> local = new List<CoinitBankController.TaxResidency>{ residency('South Africa', 'DEMO-0001', null) };
        List<List<CoinitBankController.TaxResidency>> badRows = new List<List<CoinitBankController.TaxResidency>>{
            new List<CoinitBankController.TaxResidency>(),
            new List<CoinitBankController.TaxResidency>{ residency('', 'DEMO', null) },
            new List<CoinitBankController.TaxResidency>{ residency('Kenya', null, null) },
            new List<CoinitBankController.TaxResidency>{ residency('Kenya', null, 'B') },
            new List<CoinitBankController.TaxResidency>{ residency('United States', 'DEMO-US', null) },
            new List<CoinitBankController.TaxResidency>{ local[0], local[0] }
        };
        Integer rejected = 0;
        for (List<CoinitBankController.TaxResidency> rows : badRows) {
            try {
                apply('bad@example.com', false, rows, true);
            } catch (AuraHandledException e) {
                rejected++;
            }
        }
        try {
            apply('bad@example.com', true, local, true);
        } catch (AuraHandledException e) {
            rejected++;
        }
        try {
            apply('bad@example.com', false, local, false);
        } catch (AuraHandledException e) {
            rejected++;
        }
        Assert.areEqual(8, rejected);
    }

    @IsTest
    static void rejectsBadInput() {
        Integer rejected = 0;
        try {
            CoinitBankController.submitApplication('', 'Example', 'x@example.com', 'Savings', false, null, true);
        } catch (AuraHandledException e) {
            rejected++;
        }
        try {
            invest(1, 'Salary', true, false, null);
        } catch (AuraHandledException e) {
            rejected++;
        }
        Assert.areEqual(2, rejected);
    }

    // Runs as the real site users, so it needs the site and demo customer to exist.
    @IsTest
    static void siteVisitorCanApply() {
        User guest = [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User'];
        String reference;
        System.runAs(guest) {
            reference = CoinitBankController.submitApplication('Guest', 'Example', 'guest@example.com', 'Everyday', false,
                new List<CoinitBankController.TaxResidency>{ residency('South Africa', 'DEMO-0002', null) }, true);
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Email = 'guest@example.com']);
        Assert.isNotNull(reference, 'a guest must get an application reference back');
        Assert.areEqual([SELECT Application_Ref__c FROM Lead WHERE Email = 'guest@example.com'].Application_Ref__c, reference);
    }

    private static void invest(Decimal amount, String source, Boolean sarsConsent, Boolean pep, String details) {
        CoinitBankController.submitInvestment(amount, 'Retirement', 'Growth', source, null, sarsConsent, pep, false, details);
    }

    private static User demoCustomer() {
        return [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' AND IsActive = true WITH SYSTEM_MODE LIMIT 1];
    }

    @IsTest
    static void customerCanInvest() {
        System.runAs(demoCustomer()) {
            invest(750, 'Salary', true, false, null);
        }
        Case saved = [SELECT Source_of_Funds__c, SARS_Consent__c, SARS_Consent_Answered_At__c, PEP_Self__c, Enhanced_Review_Required__c
                      FROM Case WHERE Subject = 'CoinIT demo investment request: Retirement' WITH SYSTEM_MODE];
        Assert.areEqual('Salary', saved.Source_of_Funds__c);
        Assert.isTrue(saved.SARS_Consent__c);
        Assert.isNotNull(saved.SARS_Consent_Answered_At__c);
        Assert.isFalse(saved.PEP_Self__c);
        Assert.isFalse(saved.Enhanced_Review_Required__c);
    }

    @IsTest
    static void publicOfficialIsFlaggedForReview() {
        System.runAs(demoCustomer()) {
            invest(750, 'Savings', false, true, 'Made-up example: councillor');
        }
        Assert.areEqual(1, [SELECT COUNT() FROM Case WHERE Enhanced_Review_Required__c = true AND PEP_Self__c = true WITH SYSTEM_MODE]);
    }

    @IsTest
    static void rejectsIncompleteInvestorDetails() {
        Integer rejected = 0;
        for (Integer i = 0; i < 5; i++) {
            try {
                invest(750, i == 0 ? null : i == 1 ? 'Other' : 'Salary', i == 2 ? null : true, i == 3 ? null : i == 4, null);
            } catch (AuraHandledException e) {
                rejected++;
            }
        }
        Assert.areEqual(5, rejected);
    }

    @IsTest
    static void jsonEntryPointAcceptsTheRowsAsText() {
        String reference = CoinitBankController.submitApplicationJson('Thandi', 'Example', 'json@example.com', 'Everyday', false,
            '[{"country":"South Africa","taxNumber":"******1234 (looked up, ref L-ABC123)"}]', true,
            '9004129999085', '082 555 0101', true, true);
        Lead saved = [SELECT Tax_Residencies__c, US_Person__c, Application_Ref__c FROM Lead WHERE Email = 'json@example.com'];
        System.assert(Pattern.matches('CI-\\d{4}-\\d{6}', reference), reference);
        System.assertEquals(saved.Application_Ref__c, reference);
        System.assert(saved.Tax_Residencies__c.contains('South Africa'));
        System.assertEquals(false, saved.US_Person__c);
    }

    @IsTest
    static void jsonEntryPointRejectsBadText() {
        try {
            CoinitBankController.submitApplicationJson('Thandi', 'Example', 'bad@example.com', 'Everyday', false, 'not json', true, '9004129999085', '082 555 0101', false, false);
            System.assert(false, 'bad rows should be refused');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('tax residency'));
        }
    }

    @IsTest
    static void savesIdMobileAndWhatsAppPermission() {
        String rows = '[{"country":"South Africa","taxNumber":"******1234 (looked up, ref L-ABC123)"}]';
        CoinitBankController.submitApplicationJson('Thandi', 'Example', 'wa@example.com', 'Everyday', false, rows, true, '900412 9999 085', '082 555 0101', true, true);
        Lead l = [SELECT ID_Number__c, MobilePhone, Is_WhatsApp__c, WhatsApp_Consent__c, WhatsApp_Consent_At__c, WhatsApp_Consent_Version__c FROM Lead WHERE Email = 'wa@example.com'];
        System.assertEquals('9004129999085', l.ID_Number__c);
        System.assertEquals('+27825550101', l.MobilePhone);
        System.assertEquals(true, l.WhatsApp_Consent__c);
        System.assertNotEquals(null, l.WhatsApp_Consent_At__c);
        System.assertEquals('wa-v1-2026-12', l.WhatsApp_Consent_Version__c);
    }

    @IsTest
    static void acceptsAnyThirteenDigits() {
        String rows = '[{"country":"South Africa","taxNumber":"******1234 (looked up, ref L-ABC123)"}]';
        // Wrong check digit, impossible date, unknown citizenship digit.
        List<String> ids = new List<String>{ '9004129999086', '9013329999087', '9004129999 580' };
        for (Integer i = 0; i < ids.size(); i++) {
            CoinitBankController.submitApplicationJson('Thandi', 'Example', 'any' + i + '@example.com', 'Everyday', false, rows, true, ids[i], '0825550101', false, false);
            Lead l = [SELECT ID_Number__c FROM Lead WHERE Email = :('any' + i + '@example.com')];
            Assert.areEqual(ids[i].deleteWhitespace(), l.ID_Number__c);
        }
    }

    @IsTest
    static void consentIsNotRecordedWhenTheNumberIsNotOnWhatsApp() {
        String rows = '[{"country":"South Africa","taxNumber":"******1234 (looked up, ref L-ABC123)"}]';
        CoinitBankController.submitApplicationJson('Thandi', 'Example', 'nowa@example.com', 'Everyday', false, rows, true, '9004129999085', '0825550101', false, true);
        Lead l = [SELECT Is_WhatsApp__c, WhatsApp_Consent__c, WhatsApp_Consent_At__c FROM Lead WHERE Email = 'nowa@example.com'];
        System.assertEquals(false, l.WhatsApp_Consent__c);
        System.assertEquals(null, l.WhatsApp_Consent_At__c);
    }

    @IsTest
    static void refusesABadIdOrMobile() {
        String rows = '[{"country":"South Africa","taxNumber":"******1234 (looked up, ref L-ABC123)"}]';
        for (List<String> bad : new List<List<String>>{
            new List<String>{ '900412999908', '0825550101' }, new List<String>{ '90041299990850', '0825550101' },
            new List<String>{ '900412999908A', '0825550101' }, new List<String>{ '900412-9999-085', '0825550101' },
            new List<String>{ '9004129999085', '12345' }, new List<String>{ '', '' } }) {
            try {
                CoinitBankController.submitApplicationJson('T', 'E', 'bad2@example.com', 'Everyday', false, rows, true, bad[0], bad[1], false, false);
                System.assert(false, 'should be refused: ' + bad);
            } catch (AuraHandledException e) {
                System.assertNotEquals(null, e.getMessage());
            }
        }
    }

    @IsTest
    static void waitingListKeepsNameAndEmail() {
        User guest = [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User'];
        System.runAs(guest) {
            CoinitBankController.joinWaitingList('Jo van Wyk', 'wait@example.com');
        }
        Lead l = [SELECT FirstName, LastName, Description FROM Lead WHERE Email = 'wait@example.com'];
        System.assertEquals('Jo', l.FirstName);
        System.assertEquals('van Wyk', l.LastName);
        System.assert(l.Description.contains('waiting list'));
        try {
            CoinitBankController.joinWaitingList('', 'x');
            System.assert(false, 'should be refused');
        } catch (AuraHandledException e) {
            System.assertNotEquals(null, e.getMessage());
        }
    }
}
