// Assigns the guest and customer permission sets.
Map<String, Id> sets = new Map<String, Id>();
for (PermissionSet p : [SELECT Id, Name FROM PermissionSet WHERE Name IN ('CoinIT_Bank_Guest', 'CoinIT_Bank_Customer', 'CoinIT_Bank_Demo')]) sets.put(p.Name, p.Id);
Id guest = [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User'].Id;
Id customer = [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' LIMIT 1].Id;
List<PermissionSetAssignment> wanted = new List<PermissionSetAssignment>();
for (List<Id> pair : new List<List<Id>>{ new List<Id>{ guest, sets.get('CoinIT_Bank_Guest') }, new List<Id>{ customer, sets.get('CoinIT_Bank_Customer') }, new List<Id>{ UserInfo.getUserId(), sets.get('CoinIT_Bank_Demo') } }) {
    if ([SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :pair[0] AND PermissionSetId = :pair[1]] == 0) {
        wanted.add(new PermissionSetAssignment(AssigneeId = pair[0], PermissionSetId = pair[1]));
    }
}
insert wanted;
