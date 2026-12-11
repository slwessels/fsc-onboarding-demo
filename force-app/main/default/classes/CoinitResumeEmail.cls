/**
 * Emails the "continue your application" link. Off unless an administrator ticks the switch in
 * Coinit_Switch__c AND gives the site address and a verified organisation-wide sender. A failure here
 * never stops the application being saved. The link is built from the configured address only.
 */
public without sharing class CoinitResumeEmail {
    public static void send(String toAddress, String reference, String code) {
        try {
            Coinit_Switch__c config = Coinit_Switch__c.getOrgDefaults();
            if (config?.Email_Resume_Link__c != true || String.isBlank(config.Sender_Address__c)) {
                return;
            }
            List<OrgWideEmailAddress> senders = [
                SELECT Id FROM OrgWideEmailAddress WHERE Address = :config.Sender_Address__c WITH SYSTEM_MODE LIMIT 1
            ];
            Messaging.SingleEmailMessage message = build(config, senders.isEmpty() ? null : senders[0].Id, toAddress, reference, code);
            if (message != null) {
                Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ message }, false);
            }
        } catch (Exception e) {
            // The message is not logged: it holds the secret link.
            System.debug(LoggingLevel.WARN, 'CoinIT resume email was not sent: ' + e.getTypeName());
        }
    }

    /** The message to send, or null if anything needed is missing. Nothing typed by the visitor goes into the text. */
    @TestVisible
    private static Messaging.SingleEmailMessage build(Coinit_Switch__c config, Id senderId, String toAddress, String reference, String code) {
        if (config?.Email_Resume_Link__c != true || senderId == null || String.isBlank(toAddress)
                || String.isBlank(config.Site_Url__c) || !config.Site_Url__c.startsWith('https://')) {
            return null;
        }
        String link = config.Site_Url__c.trim().removeEnd('/') + '/open-account#resume=' + reference + '.' + code;
        Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
        message.setOrgWideEmailAddressId(senderId);
        message.setToAddresses(new List<String>{ toAddress });
        message.setSubject('Continue your CoinIT application ' + reference);
        message.setPlainTextBody('Carry on with your application ' + reference + ' here:\n\n' + link
            + '\n\nKeep this link private. An unfinished application is deleted 30 days after it was last saved.'
            + '\n\nCoinIT is a demo: no account will be opened.');
        message.setSaveAsActivity(false);
        return message;
    }
}
