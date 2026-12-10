/**
 * Lets an applicant add a photo of a document to their own application. Anyone with the application
 * reference AND the email used on the application can add files. Runs without sharing because a guest cannot
 * read Leads. Demo: images only, small, a few per application.
 */
public without sharing class CoinitDocumentController {
    private static final Set<String> TYPES = new Set<String>{ 'ID document', 'Proof of address' };
    private static final Integer MAX_CHARS = 3000000;
    private static final Integer MAX_FILES = 6;

    @AuraEnabled
    public static String upload(String reference, String email, String docType, String fileName, String base64) {
        if (String.isBlank(reference) || String.isBlank(email) || !TYPES.contains(docType) || String.isBlank(base64)) {
            throw fail('Please choose a document type and a photo.');
        }
        if (base64.length() > MAX_CHARS) {
            throw fail('That photo is too large. Please take a smaller one.');
        }
        List<Lead> leads = [SELECT Id, Email FROM Lead WHERE Application_Ref__c = :reference.trim() LIMIT 1];
        if (leads.isEmpty() || String.isBlank(leads[0].Email) || leads[0].Email.toLowerCase() != email.trim().toLowerCase()) {
            throw fail('We could not match that to your application.');
        }
        Id leadId = leads[0].Id;
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink l : [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :leadId]) {
            docIds.add(l.ContentDocumentId);
        }
        if (docIds.size() >= MAX_FILES) {
            throw fail('You have added the most documents we accept for one application.');
        }
        Blob data;
        try {
            data = EncodingUtil.base64Decode(base64);
        } catch (Exception e) {
            throw fail('We could not read that photo.');
        }
        if (!looksLikeImage(data)) {
            throw fail('Please upload a photo (JPG or PNG).');
        }
        String ext = isPng(data) ? 'png' : 'jpg';
        ContentVersion version = new ContentVersion(
            Title = docType + ' - ' + reference.trim(),
            PathOnClient = (docType.replace(' ', '-').toLowerCase()) + '.' + ext,
            VersionData = data,
            Description = docType,
            Origin = 'H'
        );
        insert version;
        Id docId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :version.Id].ContentDocumentId;
        insert new ContentDocumentLink(ContentDocumentId = docId, LinkedEntityId = leadId, ShareType = 'V');
        return docType + ' received.';
    }

    private static Boolean isPng(Blob b) {
        return EncodingUtil.convertToHex(b).left(8) == '89504e47';
    }

    private static Boolean looksLikeImage(Blob b) {
        String head = EncodingUtil.convertToHex(b).left(8);
        return head == '89504e47' || head.left(4) == 'ffd8';
    }

    private static AuraHandledException fail(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        return e;
    }
}
