/** Feeds the back-office "ID check" panel: what the applicant gave, their document photo, and the simulated Home Affairs record. */
public with sharing class CoinitIdCheckController {
    public class Row {
        @AuraEnabled public String label;
        @AuraEnabled public String given;
        @AuraEnabled public String official;
        @AuraEnabled public String result; // match, mismatch, info
    }

    public class View {
        @AuraEnabled public Boolean hasLead;
        @AuraEnabled public String applicant;
        @AuraEnabled public String reference;
        @AuraEnabled public String maskedId;
        @AuraEnabled public String photoUrl;
        @AuraEnabled public String photoTitle;
        @AuraEnabled public List<Row> rows = new List<Row>();
        @AuraEnabled public CoinitHomeAffairsMock.Record official;
        @AuraEnabled public String verdict;
        @AuraEnabled public String mobile;
        @AuraEnabled public String whatsapp;
        @AuraEnabled public List<String> documents = new List<String>();
    }

    @AuraEnabled(cacheable=false)
    public static View getView(Id recordId) {
        View v = new View();
        Id leadId = recordId;
        if (recordId.getSObjectType() == ApplicationForm.SObjectType) {
            List<ApplicationForm> forms = [SELECT LeadId FROM ApplicationForm WHERE Id = :recordId WITH USER_MODE LIMIT 1];
            leadId = forms.isEmpty() ? null : forms[0].LeadId;
        }
        List<Lead> leads = leadId == null ? new List<Lead>() : [
            SELECT FirstName, LastName, Email, MobilePhone, Application_Ref__c, ID_Number__c, Is_WhatsApp__c, WhatsApp_Consent__c, WhatsApp_Consent_At__c
            FROM Lead WHERE Id = :leadId WITH USER_MODE LIMIT 1];
        v.hasLead = !leads.isEmpty();
        if (!v.hasLead) {
            return v;
        }
        Lead l = leads[0];
        v.applicant = l.FirstName + ' ' + l.LastName;
        v.reference = l.Application_Ref__c;
        v.maskedId = CoinitIdNumber.mask(l.ID_Number__c);
        v.mobile = l.MobilePhone;
        v.whatsapp = l.WhatsApp_Consent__c == true
            ? 'Yes, may contact on WhatsApp (agreed ' + (l.WhatsApp_Consent_At__c == null ? '' : l.WhatsApp_Consent_At__c.format('d MMM yyyy HH:mm')) + ')'
            : (l.Is_WhatsApp__c == true ? 'Number is on WhatsApp, but no permission to message' : 'No');

        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink link : [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :leadId WITH USER_MODE]) {
            docIds.add(link.ContentDocumentId);
        }
        for (ContentVersion cv : [SELECT Id, Title, Description FROM ContentVersion WHERE ContentDocumentId IN :docIds AND IsLatest = true WITH USER_MODE ORDER BY CreatedDate DESC]) {
            v.documents.add(cv.Title);
            if (v.photoUrl == null && cv.Description == 'ID document') {
                v.photoUrl = '/sfc/servlet.shepherd/version/download/' + cv.Id;
                v.photoTitle = cv.Title;
            }
        }

        // Photos added by the applicant are Attachments (see CoinitDocumentController).
        for (Attachment photo : [SELECT Id, Name, Description FROM Attachment WHERE ParentId = :leadId WITH USER_MODE ORDER BY CreatedDate DESC]) {
            v.documents.add(photo.Name);
            if (photo.Description == 'ID document') {
                v.photoUrl = '/servlet/servlet.FileDownload?file=' + photo.Id;
                v.photoTitle = photo.Name;
            }
        }

        CoinitHomeAffairsMock.Record o = CoinitHomeAffairsMock.lookup(l.ID_Number__c, l.FirstName, l.LastName);
        v.official = o;
        CoinitIdNumber id = CoinitIdNumber.parse(l.ID_Number__c);
        Integer misses = 0;
        if (o.status == 'Found') {
            misses += add(v, 'First name', l.FirstName, o.firstName);
            misses += add(v, 'Last name', l.LastName, o.lastName);
            v.rows.add(info('ID number', v.maskedId, v.maskedId));
            v.rows.add(info('Date of birth', id.birthDate.format(), o.birthDate.format()));
            v.rows.add(info('Gender', id.gender, o.gender));
            v.rows.add(info('Citizenship', id.citizenship, o.citizenship));
            if (o.deceased) {
                misses++;
                v.rows.add(row('Status', 'Alive (applicant)', 'Deceased', 'mismatch'));
            }
        }
        v.verdict = o.status != 'Found' ? 'No record found for this ID number' : (misses == 0 ? 'Details match the Home Affairs record' : 'Check needed: ' + misses + ' difference' + (misses == 1 ? '' : 's'));
        return v;
    }

    private static Integer add(View v, String label, String given, String official) {
        Boolean same = String.isNotBlank(given) && String.isNotBlank(official) && given.trim().equalsIgnoreCase(official.trim());
        v.rows.add(row(label, given, official, same ? 'match' : 'mismatch'));
        return same ? 0 : 1;
    }

    private static Row info(String label, String given, String official) {
        return row(label, given, official, 'info');
    }

    private static Row row(String label, String given, String official, String result) {
        Row r = new Row();
        r.label = label;
        r.given = given;
        r.official = official;
        r.result = result;
        return r;
    }
}
