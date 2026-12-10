// Made-up returning customers (see seed/returning-customers.csv). Safe to run again.
// All names, numbers and addresses are invented. No ID numbers.
List<List<String>> people = new List<List<String>>{
    new List<String>{ 'Thandi', 'Demo', 'thandi.demo@example.com', '082 555 0101', '', '12 Demo Road', 'Cape Town', 'Western Cape', '8001', '1990-04-12', 'Everyday account' },
    new List<String>{ 'Sipho', 'Nkosi', 'sipho.nkosi@example.com', '082 555 0102', '', '45 Sample Street', 'Johannesburg', 'Gauteng', '2000', '1985-09-30', 'Everyday account' },
    new List<String>{ 'Lerato', 'Mokoena', 'lerato.mokoena@example.com', '082 555 0103', '083 555 0199', '7 Example Avenue', 'Durban', 'KwaZulu-Natal', '4001', '1992-01-18', 'Savings account' },
    new List<String>{ 'Pieter', 'van der Merwe', 'pieter.vdm@example.com', '082 555 0104', '', '3 Test Lane', 'Stellenbosch', 'Western Cape', '7600', '1978-11-02', 'Everyday account' },
    new List<String>{ 'Ayesha', 'Patel', 'ayesha.patel@example.com', '082 555 0105', '', '88 Made-Up Drive', 'Gqeberha', 'Eastern Cape', '6001', '1996-06-25', 'Everyday account' }
};
Id business = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Business').getRecordTypeId();
for (List<String> p : people) {
    List<Contact> existing = [SELECT Id FROM Contact WHERE Email = :p[2] LIMIT 1];
    Contact c = existing.isEmpty() ? new Contact(Email = p[2]) : existing[0];
    if (existing.isEmpty()) {
        Account a = new Account(Name = 'CoinIT Demo ' + p[0] + ' ' + p[1], OwnerId = UserInfo.getUserId(), RecordTypeId = business);
        insert a;
        c.AccountId = a.Id;
    }
    c.FirstName = p[0]; c.LastName = p[1]; c.MobilePhone = p[3]; c.Phone = String.isBlank(p[4]) ? null : p[4];
    c.MailingStreet = p[5]; c.MailingCity = p[6]; c.MailingState = p[7]; c.MailingPostalCode = p[8]; c.MailingCountry = 'South Africa';
    c.Birthdate = Date.valueOf(p[9]);
    c.Description = 'CoinIT demo persona (made-up data). Existing product: ' + p[10];
    upsert c;
}
// The demo customer has a half-finished Savings application at step 2.
User customer = [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' LIMIT 1];
delete [SELECT Id FROM Application_Draft__c WHERE OwnerId = :customer.Id];
insert new Application_Draft__c(OwnerId = customer.Id, First_Name__c = 'Thandi', Last_Name__c = 'Demo', Email__c = 'thandi.demo@example.com',
    Account_Type__c = 'Savings', Current_Step__c = 2, Status__c = 'Draft', Saved_At__c = System.now().addDays(-1), Expires_On__c = Date.today().addDays(29),
    Payload__c = '{"mobile":"082 555 0101","city":"Cape Town"}');
