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
        /** True when another application has the same email; duplicateOf is its reference. A flag only. */
        @AuraEnabled public Boolean possibleDuplicate = false;
        @AuraEnabled public String duplicateOf;
        @AuraEnabled public String photoUrl;
        @AuraEnabled public Boolean photoIsPdf = false;
        @AuraEnabled public Boolean proofIsPdf = false;
        @AuraEnabled public String photoTitle;
        @AuraEnabled public String typedAddress;
        /** The simulated read of the proof of address. */
        @AuraEnabled public String readAddress;
        @AuraEnabled public String addressResult; // match, mismatch, none (nothing to compare)
        /** One row per address field: typed (given) next to the simulated read (official). Display only: addressResult decides. */
        @AuraEnabled public List<Row> addressRows = new List<Row>();
        @AuraEnabled public String proofType;
        @AuraEnabled public String proofDate;
        @AuraEnabled public String proofUrl;
        @AuraEnabled public String proofTitle;
        @AuraEnabled public List<Row> rows = new List<Row>();
        @AuraEnabled public CoinitHomeAffairsMock.Record official;
        @AuraEnabled public String verdict;
        /** True only when a Home Affairs record was found and nothing differs (address included). */
        @AuraEnabled public Boolean matches = false;
        @AuraEnabled public String mobile;
        @AuraEnabled public String whatsapp;
        @AuraEnabled public List<String> documents = new List<String>();
        // Display only, for the coinitApplicantDetails cards. Nothing below is used by the verdict or the approve gate.
        @AuraEnabled public String email;
        @AuraEnabled public String accountType;
        /** One line per country. A tax number is always masked. */
        @AuraEnabled public List<String> taxResidency = new List<String>();
        /** Date of birth, gender and citizenship follow from the ID number; empty when there is none. */
        @AuraEnabled public String birthDate;
        @AuraEnabled public String gender;
        @AuraEnabled public String citizenship;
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
            SELECT FirstName, LastName, Email, MobilePhone, Application_Ref__c, ID_Number__c, Is_WhatsApp__c, WhatsApp_Consent__c, WhatsApp_Consent_At__c,
                Home_Street__c, Home_Suburb__c, Home_City__c, Home_Province__c, Home_Postal_Code__c, Proof_Type__c, Proof_Date__c, Proof_Address_Read__c,
                Possible_Duplicate__c, Duplicate_Of__c, Application_Account_Type__c, Tax_Residencies__c
            FROM Lead WHERE Id = :leadId WITH USER_MODE LIMIT 1];
        v.hasLead = !leads.isEmpty();
        if (!v.hasLead) {
            return v;
        }
        Lead l = leads[0];
        v.applicant = l.FirstName + ' ' + l.LastName;
        v.reference = l.Application_Ref__c;
        v.possibleDuplicate = l.Possible_Duplicate__c == true && String.isNotBlank(l.Duplicate_Of__c);
        v.duplicateOf = v.possibleDuplicate ? l.Duplicate_Of__c : null;
        v.maskedId = CoinitIdNumber.mask(l.ID_Number__c);
        v.mobile = l.MobilePhone;
        v.whatsapp = l.WhatsApp_Consent__c == true
            ? 'Yes, may contact on WhatsApp (agreed ' + (l.WhatsApp_Consent_At__c == null ? '' : l.WhatsApp_Consent_At__c.format('d MMM yyyy HH:mm')) + ')'
            : (l.Is_WhatsApp__c == true ? 'Number is on WhatsApp, but no permission to message' : 'No');

        v.email = l.Email;
        v.accountType = l.Application_Account_Type__c;
        v.taxResidency = taxLines(l.Tax_Residencies__c);

        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink link : [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :leadId WITH USER_MODE]) {
            docIds.add(link.ContentDocumentId);
        }
        for (ContentVersion cv : [SELECT Id, Title, Description FROM ContentVersion WHERE ContentDocumentId IN :docIds AND IsLatest = true WITH USER_MODE ORDER BY CreatedDate DESC]) {
            v.documents.add(cv.Title);
            if (v.photoUrl == null && cv.Description == 'ID document') {
                v.photoUrl = '/sfc/servlet.shepherd/version/download/' + cv.Id;
                v.photoTitle = cv.Title;
                v.photoIsPdf = isPdf(cv.Title);
            }
            if (v.proofUrl == null && cv.Description == 'Proof of address') {
                v.proofUrl = '/sfc/servlet.shepherd/version/download/' + cv.Id;
                v.proofTitle = cv.Title;
                v.proofIsPdf = isPdf(cv.Title);
            }
        }

        // Photos added by the applicant are Attachments (see CoinitDocumentController).
        for (Attachment photo : [SELECT Id, Name, Description FROM Attachment WHERE ParentId = :leadId WITH USER_MODE ORDER BY CreatedDate DESC]) {
            v.documents.add(photo.Name);
            if (photo.Description == 'ID document') {
                v.photoUrl = '/servlet/servlet.FileDownload?file=' + photo.Id;
                v.photoTitle = photo.Name;
                v.photoIsPdf = isPdf(photo.Name);
            }
            if (v.proofUrl == null && photo.Description == 'Proof of address') {
                v.proofUrl = '/servlet/servlet.FileDownload?file=' + photo.Id;
                v.proofTitle = photo.Name;
                v.proofIsPdf = isPdf(photo.Name);
            }
        }

        compareAddress(v, l);

        CoinitHomeAffairsMock.Record o = CoinitHomeAffairsMock.lookup(l.ID_Number__c, l.FirstName, l.LastName);
        v.official = o;
        CoinitIdNumber id = CoinitIdNumber.lenient(l.ID_Number__c);
        String correction = id.dateCorrected ? SIMULATED_CORRECTION : '';
        v.birthDate = id.valid ? longDate(id.birthDate) + correction : null;
        v.gender = id.gender;
        v.citizenship = id.citizenship;
        Integer misses = 0;
        if (o.status == 'Found') {
            misses += add(v, 'First name', l.FirstName, o.firstName);
            misses += add(v, 'Last name', l.LastName, o.lastName);
            v.rows.add(info('ID number', v.maskedId, v.maskedId));
            v.rows.add(info('Date of birth', id.birthDate.format() + correction, o.birthDate.format() + correction));
            v.rows.add(info('Gender', id.gender, o.gender));
            v.rows.add(info('Citizenship', id.citizenship, o.citizenship));
            if (o.deceased) {
                misses++;
                v.rows.add(row('Status', 'Alive (applicant)', 'Deceased', 'mismatch'));
            }
        } else {
            noRecordRows(v, l);
        }
        Boolean addressDiffers = v.addressResult == 'mismatch';
        misses += addressDiffers ? 1 : 0;
        v.verdict = o.status != 'Found' ? 'No record found for this ID number' + (addressDiffers ? '. Proof of address does not match' : '') : (misses == 0 ? 'Details match the Home Affairs record' : 'Check needed: ' + misses + ' difference' + (misses == 1 ? '' : 's'));
        v.matches = o.status == 'Found' && misses == 0;
        return v;
    }

    // A PDF is opened in a new tab, never shown as a picture. Uploads are named with the right ending.
    private static Boolean isPdf(String name) {
        return name != null && name.toLowerCase().endsWith('.pdf');
    }

    private static String longDate(Date d) {
        return d == null ? null : DateTime.newInstance(d, Time.newInstance(12, 0, 0, 0)).format('d MMMM yyyy');
    }

    private static final String NOT_GIVEN = 'Not given';
    private static final String NOT_AVAILABLE = 'Not available';
    private static final String NO_RECORD = 'No record';
    /** Shown on both sides when the ID number has no real date and the simulated register picked the nearest one. */
    private static final String SIMULATED_CORRECTION = ' (simulated correction)';
    private static final String TAX_NUMBER = ' | Tax number: ';

    // The apply page stores masked numbers only, but the older entry point stores what it is given, so mask here as well.
    private static List<String> taxLines(String stored) {
        List<String> out = new List<String>();
        if (String.isBlank(stored)) {
            return out;
        }
        for (String line : stored.split('\\r?\\n')) {
            Integer at = line.indexOf(TAX_NUMBER);
            if (at >= 0) {
                String taxNumber = line.substring(at + TAX_NUMBER.length()).trim();
                if (!taxNumber.startsWith('****')) {
                    line = line.substring(0, at) + TAX_NUMBER + '*****' + (taxNumber.length() > 4 ? taxNumber.right(4) : '');
                }
            }
            if (String.isNotBlank(line)) {
                out.add(line.trim());
            }
        }
        return out;
    }

    // The typed address is joined the same way CoinitAddressMock.read builds the one on the proof.
    private static void compareAddress(View v, Lead l) {
        List<String> typed = new List<String>();
        for (String part : new List<String>{ l.Home_Street__c, l.Home_Suburb__c, l.Home_City__c, l.Home_Province__c, l.Home_Postal_Code__c }) {
            if (String.isNotBlank(part)) {
                typed.add(part.trim());
            }
        }
        v.typedAddress = typed.isEmpty() ? null : String.join(typed, ', ').left(255);
        v.readAddress = l.Proof_Address_Read__c;
        v.proofType = l.Proof_Type__c;
        v.proofDate = longDate(l.Proof_Date__c);
        if (v.typedAddress == null || String.isBlank(v.readAddress)) {
            v.addressResult = 'none';
        } else {
            v.addressResult = v.typedAddress.equalsIgnoreCase(v.readAddress.trim()) ? 'match' : 'mismatch';
        }
        addressRows(v, l);
    }

    private static final List<String> ADDRESS_LABELS = new List<String>{ 'Street', 'Suburb', 'City', 'Province', 'Postal code' };

    // Splits the one stored read back into the five fields. The read is the typed parts joined with ', ' (CoinitAddressMock.read).
    private static void addressRows(View v, Lead l) {
        List<String> typed = new List<String>{ l.Home_Street__c, l.Home_Suburb__c, l.Home_City__c, l.Home_Province__c, l.Home_Postal_Code__c };
        List<String> read = v.addressResult == 'none' ? new List<String>{ null, null, null, null, null } : splitRead(typed, v.readAddress.trim(), v.addressResult == 'match');
        for (Integer i = 0; i < ADDRESS_LABELS.size(); i++) {
            String given = String.isBlank(typed[i]) ? null : typed[i].trim();
            String official = String.isBlank(read[i]) ? null : read[i].trim();
            String result = 'info';
            if (v.addressResult != 'none' && (given != null || official != null)) {
                result = given != null && official != null && given.equalsIgnoreCase(official) ? 'match' : 'mismatch';
            }
            v.addressRows.add(row(ADDRESS_LABELS[i], given, official, result));
        }
    }

    private static List<String> splitRead(List<String> typed, String read, Boolean whole) {
        List<String> out = new List<String>{ null, null, null, null, null };
        List<Integer> given = new List<Integer>();
        for (Integer i = 0; i < typed.size(); i++) {
            if (String.isNotBlank(typed[i])) {
                given.add(i);
            }
        }
        if (whole) {
            // Same text as typed (letter case aside): cut it at the typed lengths, so a comma inside a field cannot shift the rest.
            Integer pos = 0;
            for (Integer i : given) {
                if (pos >= read.length()) {
                    break;
                }
                Integer stop = Math.min(pos + typed[i].trim().length(), read.length());
                out[i] = read.substring(pos, stop);
                pos = stop + 2;
            }
            return out;
        }
        List<String> parts = read.split(', ');
        if (parts.size() == given.size()) {
            for (Integer k = 0; k < parts.size(); k++) {
                out[given[k]] = parts[k];
            }
            return out;
        }
        // Different number of parts: street first, a 4-digit postal code last, then suburb, city, province in order.
        out[0] = parts.remove(0);
        if (!parts.isEmpty() && Pattern.matches('\\d{4}', parts[parts.size() - 1].trim())) {
            out[4] = parts.remove(parts.size() - 1);
        }
        for (Integer k = 0; k < parts.size(); k++) {
            Integer slot = Math.min(k + 1, 3);
            out[slot] = out[slot] == null ? parts[k] : out[slot] + ', ' + parts[k];
        }
        return out;
    }

    private static Integer add(View v, String label, String given, String official) {
        Boolean same = String.isNotBlank(given) && String.isNotBlank(official) && given.trim().equalsIgnoreCase(official.trim());
        v.rows.add(row(label, given, official, same ? 'match' : 'mismatch'));
        return same ? 0 : 1;
    }

    // No Home Affairs record (blank ID number only): still show what the customer gave, with nothing to compare it to, so never a tick or a cross.
    private static void noRecordRows(View v, Lead l) {
        v.rows.add(row('First name', orElse(l.FirstName, NOT_GIVEN), NO_RECORD, 'info'));
        v.rows.add(row('Last name', orElse(l.LastName, NOT_GIVEN), NO_RECORD, 'info'));
        v.rows.add(row('ID number', NOT_GIVEN, NO_RECORD, 'info'));
        v.rows.add(row('Date of birth', NOT_AVAILABLE, NO_RECORD, 'info'));
        v.rows.add(row('Gender', NOT_AVAILABLE, NO_RECORD, 'info'));
        v.rows.add(row('Citizenship', NOT_AVAILABLE, NO_RECORD, 'info'));
    }

    private static String orElse(String value, String fallback) {
        return String.isBlank(value) ? fallback : value;
    }

    // Not counted in the verdict (it follows from the ID number), but ticked on screen when both sides are the same.
    private static Row info(String label, String given, String official) {
        Boolean same = String.isNotBlank(given) && String.isNotBlank(official) && given.trim().equalsIgnoreCase(official.trim());
        return row(label, given, official, same ? 'match' : 'info');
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
