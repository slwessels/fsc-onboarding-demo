// Creates the demo customer. The account is owned by the running admin, who needs a role.
String username = 'coinit.customer.' + UserInfo.getOrganizationId().toLowerCase() + '@example.com';
if ([SELECT COUNT() FROM User WHERE Username = :username] == 0) {
    Account account = new Account(Name = 'CoinIT Demo Customer', OwnerId = UserInfo.getUserId(),
        RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Business').getRecordTypeId());
    insert account;
    Contact contact = new Contact(FirstName = 'Thandi', LastName = 'Demo', Email = UserInfo.getUserEmail(), AccountId = account.Id);
    insert contact;
    insert new User(
        ContactId = contact.Id, Username = username, Email = UserInfo.getUserEmail(),
        FirstName = 'Thandi', LastName = 'Demo', Alias = 'tdemo', CommunityNickname = 'thandidemo' + UserInfo.getOrganizationId().right(6),
        ProfileId = [SELECT Id FROM Profile WHERE Name = 'Customer Community Plus Login Clone'].Id,
        TimeZoneSidKey = 'Africa/Johannesburg', LocaleSidKey = 'en_ZA', LanguageLocaleKey = 'en_US', EmailEncodingKey = 'UTF-8');
}
