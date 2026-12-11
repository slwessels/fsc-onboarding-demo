/**
 * Tells an agent which items the bank already has for one application, so the customer is not asked again.
 * Returns item names and their state only, never a value. Runs without sharing and in system mode because the
 * agent user does not own the Lead: the check is that the application reference AND email both match one Lead.
 * An application that is not finished, or was refused, is never answered.
 */
public without sharing class CoinitOnFileLookup {
    @TestVisible
    private static final String CONSENT_VERSION = 'reuse-v1-2026-12';
    /** What the customer agrees to. Change the version whenever this text changes. */
    @TestVisible
    private static final String CONSENT_WORDING =
        'I agree that CoinIT may use the details and documents I gave when I applied for my account for this investment application.';
    private static final Integer PROOF_DAYS = 90;
    // Saved on an investment Case, which has no link to an application reference, so always asked.
    private static final List<String> ALWAYS_NEEDED = new List<String>{
        'Source of funds', 'Public official answers', 'Goal', 'Risk level', 'Monthly amount' };

    public class Request {
        @InvocableVariable(required=true label='Application reference')
        public String applicationReference;
        @InvocableVariable(required=true label='Email used on the application')
        public String email;
        @InvocableVariable(required=false label='Consent to re-use' description='True only if the customer agreed to re-use of their application details.')
        public Boolean consentToReuse;
    }

    public class Result {
        @InvocableVariable(label='Status' description='OK, CONSENT_NEEDED or NO_MATCH')
        public String status;
        @InvocableVariable(label='On file')
        public List<String> onFile = new List<String>();
        @InvocableVariable(label='Out of date')
        public List<String> outOfDate = new List<String>();
        @InvocableVariable(label='Needed')
        public List<String> needed = new List<String>();
    }

    @InvocableMethod(label='CoinIT: what is on file'
        description='Given an application reference, email and consent, lists which items are on file, out of date or needed. Never returns values.')
    public static List<Result> lookup(List<Request> requests) {
        Set<String> references = new Set<String>();
        for (Request r : requests) {
            if (r.consentToReuse == true && isComplete(r.applicationReference, r.email)) {
                references.add(r.applicationReference.trim());
            }
        }
        Map<String, Lead> leads = new Map<String, Lead>();
        if (!references.isEmpty()) {
            for (Lead l : [SELECT FirstName, LastName, Email, MobilePhone, Application_Ref__c, ID_Number__c,
                                  Tax_Declared_At__c, Tax_Residencies__c, Proof_Date__c
                           FROM Lead WHERE Application_Ref__c IN :references AND IsConverted = false
                               AND Application_Status__c NOT IN ('In progress', 'Declined') WITH SYSTEM_MODE]) {
                if (isComplete(l.Application_Ref__c, l.Email)) {
                    leads.put(key(l.Application_Ref__c, l.Email), l);
                }
            }
        }

        List<Result> results = new List<Result>();
        List<Lead> matched = new List<Lead>();
        Map<Id, Lead> consents = new Map<Id, Lead>();
        for (Request r : requests) {
            Result result = new Result();
            results.add(result);
            Lead l = null;
            if (r.consentToReuse != true) {
                result.status = 'CONSENT_NEEDED';
            } else {
                l = isComplete(r.applicationReference, r.email) ? leads.get(key(r.applicationReference, r.email)) : null;
                result.status = l == null ? 'NO_MATCH' : 'OK';
            }
            matched.add(l);
            if (l != null) {
                consents.put(l.Id, new Lead(Id = l.Id, Reuse_Consent_At__c = System.now(), Reuse_Consent_Version__c = CONSENT_VERSION));
            }
        }
        if (consents.isEmpty()) {
            return results;
        }
        update as system consents.values();
        Map<Id, Map<String, Date>> files = newestUploads(consents.keySet());

        for (Integer i = 0; i < results.size(); i++) {
            if (matched[i] != null) {
                sort(results[i], matched[i], files.get(matched[i].Id));
            }
        }
        return results;
    }

    /**
     * For each Lead, the upload date of the newest document of each type. The apply page saves photos as
     * Attachments; Files on the Lead count too.
     */
    private static Map<Id, Map<String, Date>> newestUploads(Set<Id> leadIds) {
        Map<Id, Map<String, Date>> newest = new Map<Id, Map<String, Date>>();
        for (Id leadId : leadIds) {
            newest.put(leadId, new Map<String, Date>());
        }
        for (Attachment photo : [SELECT ParentId, Description, CreatedDate FROM Attachment
                                 WHERE ParentId IN :leadIds WITH SYSTEM_MODE]) {
            keepNewest(newest.get(photo.ParentId), photo.Description, photo.CreatedDate);
        }
        List<ContentDocumentLink> links = [SELECT ContentDocumentId, LinkedEntityId FROM ContentDocumentLink
                                           WHERE LinkedEntityId IN :leadIds WITH SYSTEM_MODE];
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink link : links) {
            docIds.add(link.ContentDocumentId);
        }
        Map<Id, ContentVersion> versions = new Map<Id, ContentVersion>();
        for (ContentVersion v : [SELECT ContentDocumentId, Description, CreatedDate FROM ContentVersion
                                 WHERE ContentDocumentId IN :docIds AND IsLatest = true WITH SYSTEM_MODE]) {
            versions.put(v.ContentDocumentId, v);
        }
        for (ContentDocumentLink link : links) {
            ContentVersion v = versions.get(link.ContentDocumentId);
            if (v != null) {
                keepNewest(newest.get(link.LinkedEntityId), v.Description, v.CreatedDate);
            }
        }
        return newest;
    }

    private static void keepNewest(Map<String, Date> byType, String docType, Datetime created) {
        Date uploaded = southAfricanDate(created);
        if (docType != null && (!byType.containsKey(docType) || byType.get(docType) < uploaded)) {
            byType.put(docType, uploaded);
        }
    }

    // The date in South Africa: the running user may be set to another time zone.
    private static Date southAfricanDate(Datetime moment) {
        return Date.valueOf(moment.format('yyyy-MM-dd', 'Africa/Johannesburg'));
    }

    private static void sort(Result result, Lead l, Map<String, Date> files) {
        add(result, 'Name and contact', String.isNotBlank(l.FirstName) && String.isNotBlank(l.LastName)
            && String.isNotBlank(l.Email) && String.isNotBlank(l.MobilePhone));
        add(result, 'Identity check', files.containsKey('ID document') && identityMatches(l));
        add(result, 'Tax residency', l.Tax_Declared_At__c != null && String.isNotBlank(l.Tax_Residencies__c));
        result.needed.add('Tax number permission');
        // No photo means needed, whatever date the Lead holds. The applicant's document date wins over the upload date.
        Date proof = files.get('Proof of address');
        if (proof != null && l.Proof_Date__c != null) {
            proof = l.Proof_Date__c;
        }
        if (proof != null && proof.daysBetween(southAfricanDate(System.now())) > PROOF_DAYS) {
            result.outOfDate.add('Proof of address');
        } else {
            add(result, 'Proof of address', proof != null);
        }
        result.needed.addAll(ALWAYS_NEEDED);
    }

    private static void add(Result result, String item, Boolean held) {
        if (held) {
            result.onFile.add(item);
        } else {
            result.needed.add(item);
        }
    }

    private static Boolean identityMatches(Lead l) {
        CoinitHomeAffairsMock.Record official = CoinitHomeAffairsMock.lookup(l.ID_Number__c, l.FirstName, l.LastName);
        return official.status == 'Found' && !official.deceased
            && same(l.FirstName, official.firstName) && same(l.LastName, official.lastName);
    }

    private static Boolean same(String given, String official) {
        return String.isNotBlank(given) && String.isNotBlank(official) && given.trim().equalsIgnoreCase(official.trim());
    }

    // A blank reference or email never matches anything.
    private static Boolean isComplete(String reference, String email) {
        return String.isNotBlank(reference) && String.isNotBlank(email);
    }

    private static String key(String reference, String email) {
        return reference.trim().toLowerCase() + '|' + email.trim().toLowerCase();
    }
}
