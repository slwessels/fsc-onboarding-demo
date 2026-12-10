// Gives the demo customer the draft permission set.
Id set1 = [SELECT Id FROM PermissionSet WHERE Name = 'CoinIT_Bank_Drafts'].Id;
Id customer = [SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' LIMIT 1].Id;
if ([SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :customer AND PermissionSetId = :set1] == 0) {
    insert new PermissionSetAssignment(AssigneeId = customer, PermissionSetId = set1);
}
// The admin who runs the tests and demos needs it as well.
Id admin = UserInfo.getUserId();
if ([SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :admin AND PermissionSetId = :set1] == 0) {
    insert new PermissionSetAssignment(AssigneeId = admin, PermissionSetId = set1);
}
