// Gives the guest, the demo customer and the admin the mock tax lookup permission set.
Id set1 = [SELECT Id FROM PermissionSet WHERE Name = 'CoinIT_Bank_TaxLookup'].Id;
List<Id> people = new List<Id>{
    [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User'].Id,
    [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' LIMIT 1].Id,
    UserInfo.getUserId() };
for (Id who : people) {
    if ([SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :who AND PermissionSetId = :set1] == 0) {
        insert new PermissionSetAssignment(AssigneeId = who, PermissionSetId = set1);
    }
}
