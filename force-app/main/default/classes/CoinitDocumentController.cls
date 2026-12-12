/**
 * Photos of documents on an unfinished application. The caller proves it is theirs with the reference AND the
 * resume code, the same rule as CoinitApplicationController. Runs without sharing and in system mode because a
 * guest cannot read Leads or attach to them. One photo per document type: a re-take replaces it.
 * The photos are Attachments, not Files: a guest cannot see a File again once it has made it, even in system
 * mode, so it could never replace one.
 */
public without sharing class CoinitDocumentController {
    private static final String ID_DOCUMENT = 'ID document';
    private static final String PROOF = 'Proof of address';
    private static final Set<String> TYPES = new Set<String>{ ID_DOCUMENT, PROOF };
    private static final Set<String> PROOF_TYPES = new Set<String>{ 'Bill', 'Bank statement', 'Lease' };
    // A photo (the page shrinks it first), as text, kept well inside the Apex heap.
    @TestVisible private static Integer maxChars = 2000000;
    // A PDF is not shrunk: up to 1.5 MB of file = 2 million base64 characters. More does not fit the 6 MB synchronous heap (owner decision 2026-12-12).
    @TestVisible private static Integer maxPdfChars = 2000000;
    // Replaced photos sit in the recycle bin for a while, so re-takes are counted and capped too.
    @TestVisible private static final Integer MAX_UPLOADS = 20;

    public class Received {
        /** The simulated read of a proof of address; null for an ID document. */
        @AuraEnabled public String readAddress;
    }

    public class Status {
        @AuraEnabled public Boolean hasId = false;
        @AuraEnabled public Boolean hasAddress = false;
        @AuraEnabled public String readAddress;
        @AuraEnabled public String proofType;
        @AuraEnabled public Date proofDate;
    }

    @AuraEnabled
    public static Received upload(String reference, String code, String docType, String fileName, String base64,
            String proofType, Date documentDate, String addressJson) {
        Id leadId = CoinitApplicationController.requireOpen(reference, code).Id;
        if (!TYPES.contains(docType) || String.isBlank(base64)) {
            throw fail('Please choose a photo or a PDF.');
        }
        if (base64.length() > maxPdfChars) {
            throw fail('That file is too large. A PDF can be up to 1.5 MB. Please use a smaller PDF or a photo.');
        }
        String head;
        try {
            // Only the first bytes: turning the whole file into hex would run out of memory.
            head = EncodingUtil.convertToHex(EncodingUtil.base64Decode(base64.left(8))).left(8);
        } catch (Exception e) {
            throw fail('We could not read that file.');
        }
        Boolean png = head == '89504e47';
        Boolean pdf = head == '25504446'; // %PDF
        if (!png && !pdf && !head.startsWith('ffd8ff')) {
            throw fail('Please upload a photo (JPG or PNG) or a PDF.');
        }
        if (!pdf && base64.length() > maxChars) {
            throw fail('That photo is too large. Please take a smaller one.');
        }
        Blob data;
        try {
            data = EncodingUtil.base64Decode(base64);
        } catch (Exception e) {
            throw fail('We could not read that file.');
        }
        if (docType == PROOF) {
            if (!PROOF_TYPES.contains(proofType)) {
                throw fail('Please choose bill, bank statement or lease.');
            }
            if (documentDate == null || documentDate > today() || documentDate < today().addMonths(-3)) {
                throw fail('Please use a document dated within the last 3 months.');
            }
        }
        Lead applicant = [SELECT Id, Document_Uploads__c FROM Lead WHERE Id = :leadId WITH SYSTEM_MODE FOR UPDATE];
        Integer uploads = applicant.Document_Uploads__c == null ? 0 : applicant.Document_Uploads__c.intValue();
        if (uploads >= MAX_UPLOADS) {
            throw fail('You have added the most photos we accept for one application.');
        }
        applicant.Document_Uploads__c = uploads + 1;
        applicant.Application_Saved_At__c = System.now();
        Received result = new Received();
        if (docType == PROOF) {
            String read = CoinitAddressMock.read(addressJson, fileName);
            // Nothing typed yet: keep no read at all (not the stand-in), so no false Mismatch. Saving the address fills it.
            result.readAddress = CoinitAddressMock.isPlaceholder(read) ? null : read;
            applicant.Proof_Type__c = proofType;
            applicant.Proof_Date__c = documentDate;
            applicant.Proof_Address_Read__c = result.readAddress;
        }
        List<Attachment> earlier = photos(leadId, docType);
        try {
            insert as system new Attachment(
                ParentId = leadId,
                Name = docType + ' - ' + reference.trim() + (png ? '.png' : pdf ? '.pdf' : '.jpg'),
                ContentType = png ? 'image/png' : pdf ? 'application/pdf' : 'image/jpeg',
                Description = docType,
                Body = data
            );
            delete as system earlier;
            update as system applicant;
        } catch (DmlException e) {
            // The exception rolls the whole upload back, so an earlier photo is kept.
            throw fail('We could not save that photo. Please try again.');
        }
        return result;
    }

    /** What is already saved, so the page can say so after a resume. */
    @AuraEnabled
    public static Status status(String reference, String code) {
        Id leadId = CoinitApplicationController.requireOpen(reference, code).Id;
        Status result = new Status();
        result.hasId = !photos(leadId, ID_DOCUMENT).isEmpty();
        result.hasAddress = !photos(leadId, PROOF).isEmpty();
        if (result.hasAddress) {
            Lead proof = [SELECT Proof_Type__c, Proof_Date__c, Proof_Address_Read__c FROM Lead WHERE Id = :leadId WITH SYSTEM_MODE];
            result.readAddress = proof.Proof_Address_Read__c;
            result.proofType = proof.Proof_Type__c;
            result.proofDate = proof.Proof_Date__c;
        }
        return result;
    }

    /** A plain message naming the photo a submit still needs, or null when both are saved. */
    public static String missingPhotos(Id leadId) {
        Boolean hasId = !photos(leadId, ID_DOCUMENT).isEmpty();
        Boolean hasAddress = !photos(leadId, PROOF).isEmpty();
        if (hasId && hasAddress) {
            return null;
        }
        return 'Please add ' + (!hasId && !hasAddress ? 'your ID photo and your proof of address' : !hasId ? 'your ID photo' : 'your proof of address')
            + ' before you submit.';
    }

    // Today in South Africa: the guest user may be set to another time zone.
    @TestVisible private static Date today() {
        return Date.valueOf(System.now().format('yyyy-MM-dd', 'Africa/Johannesburg'));
    }

    // The photos of one type on an application.
    private static List<Attachment> photos(Id leadId, String docType) {
        List<Attachment> found = new List<Attachment>();
        for (Attachment photo : [SELECT Id, Description FROM Attachment WHERE ParentId = :leadId WITH SYSTEM_MODE]) {
            if (photo.Description == docType) {
                found.add(photo);
            }
        }
        return found;
    }

    private static AuraHandledException fail(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        return e;
    }
}
