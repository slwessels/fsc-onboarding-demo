@IsTest
private class CoinitInvestRename_Test {
    private static final String TAIL = 'zztest' + UserInfo.getOrganizationId().toLowerCase() + '@example.com';

    // The owner of a customer account needs a role.
    private static User owner() {
        UserRole role = new UserRole(Name = 'Zztest Rename');
        insert role;
        User u = new User(
            LastName = 'Zzowner', Alias = 'zzown', Username = 'zzowner.' + TAIL, Email = 'zzowner@example.com',
            CommunityNickname = 'zzowner.rename', UserRoleId = role.Id,
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'System Administrator'].Id,
            TimeZoneSidKey = 'Africa/Johannesburg', LocaleSidKey = 'en_ZA', LanguageLocaleKey = 'en_US', EmailEncodingKey = 'UTF-8');
        insert u;
        return u;
    }

    private static Contact makeCustomer(String first, String surname) {
        Account a = new Account(Name = 'CoinIT Demo ' + first + ' ' + surname,
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Business').getRecordTypeId());
        insert a;
        Contact c = new Contact(FirstName = first, LastName = surname, AccountId = a.Id, MobilePhone = '082 555 0102',
            Email = first.toLowerCase() + '.' + surname.toLowerCase() + '@example.com');
        insert c;
        return c;
    }

    private static User makeLogin(Contact c, String username) {
        User u = new User(
            ContactId = c.Id, FirstName = 'Sipho', LastName = 'Nkosi', Alias = 'zzold', CommunityNickname = 'zzold.rename',
            Username = username, Email = 'zzinbox@example.com',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Customer Community Plus Login Clone'].Id,
            TimeZoneSidKey = 'Africa/Johannesburg', LocaleSidKey = 'en_ZA', LanguageLocaleKey = 'en_US', EmailEncodingKey = 'UTF-8');
        insert u;
        return u;
    }

    private static String errorFrom(Boolean login) {
        try {
            String result = login ? CoinitInvestRename.login() : CoinitInvestRename.customer();
            return 'no error: ' + result;
        } catch (CoinitInvestRename.RenameException e) {
            return e.getMessage();
        }
    }

    @IsTest
    static void renamesOnlyThisCustomerAndIsRerunnable() {
        System.runAs(owner()) {
            Contact c = makeCustomer('Sipho', 'Nkosi');
            Contact other = makeCustomer('Sipho', 'Zzother');
            Lead seeded = new Lead(FirstName = 'Sipho', LastName = 'Seed1', Company = 'x', Email = 'zzseed.001@example.com');
            insert seeded;

            System.assertEquals(CoinitInvestRename.RENAMED, CoinitInvestRename.customer());
            System.assertEquals(CoinitInvestRename.DONE, CoinitInvestRename.customer());

            Contact after = [SELECT FirstName, LastName, Email, MobilePhone, Account.Name FROM Contact WHERE Id = :c.Id];
            System.assertEquals('Thabo', after.FirstName);
            System.assertEquals('Nkosi', after.LastName);
            System.assertEquals('thabo.nkosi@example.com', after.Email);
            System.assertEquals('082 555 0102', after.MobilePhone);
            System.assertEquals('CoinIT Demo Thabo Nkosi', after.Account.Name);
            Contact untouched = [SELECT FirstName, Email, Account.Name FROM Contact WHERE Id = :other.Id];
            System.assertEquals('Sipho', untouched.FirstName);
            System.assertEquals('sipho.zzother@example.com', untouched.Email);
            System.assertEquals('CoinIT Demo Sipho Zzother', untouched.Account.Name);
            System.assertEquals('Sipho', [SELECT FirstName FROM Lead WHERE Id = :seeded.Id].FirstName);
        }
    }

    @IsTest
    static void customerStopsUnlessExactlyTheExpectedRecord() {
        System.runAs(owner()) {
            System.assert(errorFrom(false).contains('found 0'), errorFrom(false));
            Contact c = makeCustomer('Sipho', 'Nkosi');
            update new Account(Id = c.AccountId, Name = 'Zz something else');
            System.assert(errorFrom(false).contains('not in the expected state'), errorFrom(false));
            System.assertEquals('Sipho', [SELECT FirstName FROM Contact WHERE Id = :c.Id].FirstName);
            makeCustomer('Thabo', 'Nkosi');
            System.assert(errorFrom(false).contains('found 2'), errorFrom(false));
        }
    }

    @IsTest
    static void renamesLoginAndKeepsEmailAndProfile() {
        System.runAs(owner()) {
            User before = makeLogin(makeCustomer('Sipho', 'Nkosi'), 'coinit.sipho.' + TAIL);
            System.assert(errorFrom(true).contains('Rename the customer first'), errorFrom(true));
            CoinitInvestRename.customer();

            System.assertEquals(CoinitInvestRename.RENAMED, CoinitInvestRename.login());
            System.assertEquals(CoinitInvestRename.DONE, CoinitInvestRename.login());

            User after = [SELECT FirstName, LastName, Username, Alias, CommunityNickname, Email, ProfileId, IsActive FROM User WHERE Id = :before.Id];
            System.assertEquals('Thabo', after.FirstName);
            System.assertEquals('Nkosi', after.LastName);
            System.assertEquals('coinit.thabo.' + TAIL, after.Username);
            System.assertEquals('tnkos', after.Alias);
            System.assertEquals('thabo.nkosi', after.CommunityNickname);
            System.assertEquals('zzinbox@example.com', after.Email);
            System.assertEquals(before.ProfileId, after.ProfileId);
            System.assertEquals(true, after.IsActive);
        }
    }

    @IsTest
    static void loginStopsWhenMissingOrUnexpected() {
        System.runAs(owner()) {
            Contact c = makeCustomer('Sipho', 'Nkosi');
            CoinitInvestRename.customer();
            System.assert(errorFrom(true).contains('found 0'), errorFrom(true));
            User u = makeLogin(c, 'zz.unexpected.' + TAIL);
            System.assert(errorFrom(true).contains('not in the expected state'), errorFrom(true));
            System.assertEquals('Sipho', [SELECT FirstName FROM User WHERE Id = :u.Id].FirstName);
        }
    }
}
