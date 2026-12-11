@IsTest
private class CoinitResumeEmail_Test {
    private static final String CODE = 'abc123';
    private static final Id SENDER = '0D2000000000001AAA';

    private static Coinit_Switch__c switchOn() {
        return new Coinit_Switch__c(Email_Resume_Link__c = true, Site_Url__c = 'https://demo.example.com/coinit/', Sender_Address__c = 'nobody@example.com');
    }

    private static User guestUser() {
        return [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User' WITH SYSTEM_MODE];
    }

    private static void startAsGuest() {
        System.runAs(guestUser()) {
            Test.startTest();
            CoinitApplicationController.start('Thandi', 'Example', 'mail@example.com', '0825550101', '9004129999085', 'Savings', false, false, null, null);
            Assert.areEqual(0, Limits.getEmailInvocations(), 'no email may be sent');
            Test.stopTest();
        }
    }

    @IsTest
    static void noSwitchRecordMeansNoEmail() {
        startAsGuest();
    }

    @IsTest
    static void switchOffMeansNoEmail() {
        Coinit_Switch__c off = switchOn();
        off.Email_Resume_Link__c = false;
        insert as system off;
        startAsGuest();
    }

    @IsTest
    static void unknownSenderMeansNoEmailAndSavingStillWorks() {
        insert as system switchOn();
        startAsGuest();
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Email = 'mail@example.com' WITH SYSTEM_MODE]);
    }

    @IsTest
    static void buildsNothingUnlessEverythingIsConfigured() {
        Coinit_Switch__c off = switchOn();
        off.Email_Resume_Link__c = false;
        Coinit_Switch__c noUrl = switchOn();
        noUrl.Site_Url__c = null;
        Coinit_Switch__c plainHttp = switchOn();
        plainHttp.Site_Url__c = 'http://demo.example.com/coinit';
        for (Coinit_Switch__c config : new List<Coinit_Switch__c>{ null, new Coinit_Switch__c(), off, noUrl, plainHttp }) {
            Assert.isNull(CoinitResumeEmail.build(config, SENDER, 'mail@example.com', 'CI-2026-123456', CODE));
        }
        Assert.isNull(CoinitResumeEmail.build(switchOn(), null, 'mail@example.com', 'CI-2026-123456', CODE));
    }

    @IsTest
    static void buildsTheLinkFromTheConfiguredAddressOnly() {
        Messaging.SingleEmailMessage message = CoinitResumeEmail.build(switchOn(), SENDER, 'mail@example.com', 'CI-2026-123456', CODE);
        Assert.areEqual(new List<String>{ 'mail@example.com' }, message.getToAddresses());
        Assert.areEqual(SENDER, message.getOrgWideEmailAddressId());
        Assert.isTrue(message.getSubject().contains('CI-2026-123456'));
        Assert.isTrue(message.getPlainTextBody().contains('https://demo.example.com/coinit/open-account#resume=CI-2026-123456.' + CODE));
        Assert.isTrue(message.getPlainTextBody().contains('demo'));
    }
}
