// Lets the admin and the guest site user see the application reference field.
Id set1 = [SELECT Id FROM PermissionSet WHERE Name = 'CoinIT_Bank_Reference'].Id;
List<Id> people = new List<Id>{
    UserInfo.getUserId(),
    [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User'].Id };
for (Id who : people) {
    if ([SELECT COUNT() FROM PermissionSetAssignment WHERE AssigneeId = :who AND PermissionSetId = :set1] == 0) {
        insert new PermissionSetAssignment(AssigneeId = who, PermissionSetId = set1);
    }
}
