/**
 * One-off, re-runnable rename of the investment demo customer from Sipho Nkosi to Thabo Nkosi (made-up data).
 * customer() renames the contact and its account. login() renames the site user. They must run in separate
 * transactions, customer() first, because Salesforce does not allow user and customer record changes together.
 * Both find the customer by the made-up contact email, never by first name, so the seeded Leads and other
 * customers called Sipho are not touched. Each stops with an error unless it finds exactly the expected record.
 * The password, the delivery email of the user and all permissions stay as they are.
 */
public with sharing class CoinitInvestRename {
    public class RenameException extends Exception {}

    public static final String DONE = 'ALREADY DONE';
    public static final String RENAMED = 'RENAMED';
    private static final String SURNAME = 'Nkosi';
    private static final String OLD_FIRST = 'Sipho';
    private static final String NEW_FIRST = 'Thabo';
    private static final String OLD_EMAIL = 'sipho.nkosi@example.com';
    private static final String NEW_EMAIL = 'thabo.nkosi@example.com';
    private static final String OLD_ACCOUNT = 'CoinIT Demo Sipho Nkosi';
    private static final String NEW_ACCOUNT = 'CoinIT Demo Thabo Nkosi';
    private static final String OLD_LOGIN = 'coinit.sipho.';
    private static final String NEW_LOGIN = 'coinit.thabo.';

    public static String customer() {
        Contact c = findContact();
        if (c.Email == NEW_EMAIL && c.FirstName == NEW_FIRST && c.Account.Name == NEW_ACCOUNT) {
            return DONE;
        }
        if (c.Email != OLD_EMAIL || c.FirstName != OLD_FIRST || c.Account.Name != OLD_ACCOUNT) {
            throw new RenameException('The customer is not in the expected state. Nothing was changed.');
        }
        update new Account(Id = c.AccountId, Name = NEW_ACCOUNT);
        update new Contact(Id = c.Id, FirstName = NEW_FIRST, Email = NEW_EMAIL);
        return RENAMED;
    }

    public static String login() {
        Contact c = findContact();
        if (c.Email != NEW_EMAIL || c.FirstName != NEW_FIRST) {
            throw new RenameException('Rename the customer first (script 16). Nothing was changed.');
        }
        List<User> users = [SELECT Id, FirstName, LastName, Username FROM User WHERE ContactId = :c.Id];
        if (users.size() != 1 || users[0].LastName != SURNAME) {
            throw new RenameException('Expected exactly one login for the customer, found ' + users.size() + '. Nothing was changed.');
        }
        User u = users[0];
        if (u.FirstName == NEW_FIRST && u.Username.startsWith(NEW_LOGIN)) {
            return DONE;
        }
        if (u.FirstName != OLD_FIRST || !u.Username.startsWith(OLD_LOGIN)) {
            throw new RenameException('The login is not in the expected state. Nothing was changed.');
        }
        User change = new User(
            Id = u.Id,
            FirstName = NEW_FIRST,
            Username = NEW_LOGIN + u.Username.removeStart(OLD_LOGIN),
            CommunityNickname = 'thabo.nkosi',
            Alias = 'tnkos'
        );
        // No email to the inbox behind the demo login.
        Database.DMLOptions quiet = new Database.DMLOptions();
        quiet.EmailHeader.triggerUserEmail = false;
        quiet.optAllOrNone = true;
        change.setOptions(quiet);
        update change;
        return RENAMED;
    }

    private static Contact findContact() {
        List<Contact> found = [
            SELECT Id, FirstName, Email, AccountId, Account.Name
            FROM Contact
            WHERE Email IN (:OLD_EMAIL, :NEW_EMAIL) AND LastName = :SURNAME
        ];
        if (found.size() != 1) {
            throw new RenameException('Expected exactly one customer, found ' + found.size() + '. Nothing was changed.');
        }
        return found[0];
    }
}
