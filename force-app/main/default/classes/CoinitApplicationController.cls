/**
 * Saves an application screen by screen, as one Lead. Runs without sharing and in system mode because a guest
 * cannot read or edit Leads. So every method that reads or changes an existing application first checks the
 * reference AND the secret resume code (stored only as a hash), and only listed fields are ever written.
 */
public without sharing class CoinitApplicationController {
    private static final String OPEN = 'In progress';
    private static final String SUBMITTED = 'Submitted';
    private static final String NO_MATCH = 'We could not open that application. The link may be wrong or out of date. Please start again.';
    private static final Set<String> PROVINCES = new Set<String>{ 'Eastern Cape', 'Free State', 'Gauteng', 'KwaZulu-Natal', 'Limpopo',
        'Mpumalanga', 'North West', 'Northern Cape', 'Western Cape' };

    private static final List<String> CHANNELS = new List<String>{ 'Email', 'SMS', 'App', 'Web', 'Influencer', 'Agent network' };

    public class Started {
        @AuraEnabled public String reference;
        @AuraEnabled public String resumeCode;
    }

    /** What the page gets back to carry on. The ID number is only ever masked. */
    public class Saved {
        @AuraEnabled public String reference;
        @AuraEnabled public String resumeCode;
        @AuraEnabled public Boolean submitted = false;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public String email;
        @AuraEnabled public String mobile;
        @AuraEnabled public String accountType;
        @AuraEnabled public Boolean isWhatsApp;
        @AuraEnabled public Boolean whatsAppConsent;
        @AuraEnabled public String maskedId;
        @AuraEnabled public Integer step;
        @AuraEnabled public String southAfricanTaxJson;
        /** The foreign tax answers; both null until screen 4 has been saved. */
        @AuraEnabled public Boolean usPerson;
        @AuraEnabled public String otherTaxJson;
        @AuraEnabled public String street;
        @AuraEnabled public String suburb;
        @AuraEnabled public String city;
        @AuraEnabled public String province;
        @AuraEnabled public String postalCode;
    }

    /** The marketing channel from the link: only the six known names are kept (any letter case), anything else is Web. */
    public static String channelOf(String channel) {
        if (String.isNotBlank(channel)) {
            for (String known : CHANNELS) {
                if (known.equalsIgnoreCase(channel.trim())) {
                    return known;
                }
            }
        }
        return 'Web';
    }

    /** Screen 1 for a new applicant. The reference and code are made here, never read back. */
    @AuraEnabled
    public static Started start(String firstName, String lastName, String email, String mobile, String idNumber,
            String accountType, Boolean isWhatsApp, Boolean whatsAppConsent, String channel) {
        Lead applicant = new Lead(Application_Status__c = OPEN, Application_Step__c = 2, Started_On__c = Date.today(),
            Source_Channel__c = channelOf(channel));
        aboutYou(applicant, firstName, lastName, email, mobile, idNumber, accountType, isWhatsApp, whatsAppConsent);
        Started result = new Started();
        result.resumeCode = newCode();
        applicant.Resume_Code_Hash__c = hash(result.resumeCode);
        for (Integer attempt = 1; attempt <= 3 && result.reference == null; attempt++) {
            applicant.Application_Ref__c = CoinitBankController.newReference();
            try {
                insert as system applicant;
                result.reference = applicant.Application_Ref__c;
            } catch (DmlException e) {
                if (attempt == 3 || !e.getMessage().contains('DUPLICATE_VALUE')) {
                    throw couldNotSave();
                }
            }
        }
        CoinitResumeEmail.send(applicant.Email, result.reference, result.resumeCode);
        return result;
    }

    /** Screen 1 again. A blank ID number keeps the one already saved. */
    @AuraEnabled
    public static void saveAboutYou(String reference, String code, String firstName, String lastName, String email, String mobile,
            String idNumber, String accountType, Boolean isWhatsApp, Boolean whatsAppConsent) {
        Lead applicant = requireOpen(reference, code);
        aboutYou(applicant, firstName, lastName, email, mobile, idNumber, accountType, isWhatsApp, whatsAppConsent);
        save(applicant);
    }

    /** Screen 2: where the applicant lives. Every part is required. */
    @AuraEnabled
    public static void saveAddress(String reference, String code, String street, String suburb, String city, String province,
            String postalCode) {
        Lead applicant = requireOpen(reference, code);
        if (String.isBlank(street) || String.isBlank(suburb) || String.isBlank(city) || String.isBlank(province)
                || String.isBlank(postalCode)) {
            throw fail('Please complete your address.');
        }
        if (!PROVINCES.contains(province.trim())) {
            throw fail('Please choose your province.');
        }
        if (!Pattern.matches('[0-9]{4}', postalCode.trim())) {
            throw fail('Your postal code should be 4 digits.');
        }
        applicant.Home_Street__c = street.trim().left(120);
        applicant.Home_Suburb__c = suburb.trim().left(80);
        applicant.Home_City__c = city.trim().left(80);
        applicant.Home_Province__c = province.trim();
        applicant.Home_Postal_Code__c = postalCode.trim();
        reached(applicant, 3);
        save(applicant);
    }

    /** Screen 3: the South African tax answer, as JSON text {taxNumber, noTinReason, explanation}. */
    @AuraEnabled
    public static void saveSouthAfricanTax(String reference, String code, String answerJson) {
        Lead applicant = requireOpen(reference, code);
        CoinitBankController.TaxResidency row;
        try {
            row = (CoinitBankController.TaxResidency) JSON.deserialize(answerJson, CoinitBankController.TaxResidency.class);
        } catch (Exception e) {
            throw fail('Please answer the tax residency questions.');
        }
        if (row == null) {
            throw fail('Please answer the tax residency questions.');
        }
        row.country = 'South Africa';
        CoinitBankController.checkResidencies(false, new List<CoinitBankController.TaxResidency>{ row });
        // The foreign tax answers live in the same field and are kept.
        Map<String, Object> answers = answersOf(applicant);
        answers.remove('taxNumber');
        answers.remove('noTinReason');
        answers.remove('explanation');
        answers.putAll(stored(row));
        applicant.Application_Answers__c = JSON.serialize(answers);
        reached(applicant, 4);
        save(applicant);
    }

    /** Screen 4: the US answer and every country other than South Africa, as a JSON list (empty when there is none). */
    @AuraEnabled
    public static void saveForeignTax(String reference, String code, Boolean usPerson, String residenciesJson) {
        Lead applicant = requireOpen(reference, code);
        List<CoinitBankController.TaxResidency> rows = CoinitBankController.parseResidencies(residenciesJson);
        if (usPerson == null || rows == null) {
            throw fail('Please answer the tax residency questions.');
        }
        Map<String, Object> answers = answersOf(applicant);
        if (!answers.containsKey('taxNumber') && !answers.containsKey('noTinReason')) {
            throw fail('Please answer the South African tax question first.');
        }
        // Checked together with the saved South African row, so the same rules apply as at submit.
        List<CoinitBankController.TaxResidency> all = new List<CoinitBankController.TaxResidency>();
        CoinitBankController.TaxResidency home = new CoinitBankController.TaxResidency();
        home.country = 'South Africa';
        home.taxNumber = (String) answers.get('taxNumber');
        home.noTinReason = (String) answers.get('noTinReason');
        home.explanation = (String) answers.get('explanation');
        all.add(home);
        for (CoinitBankController.TaxResidency row : rows) {
            if (row == null || row.country?.trim().equalsIgnoreCase('South Africa') == true) {
                throw fail('Please answer the tax residency questions.');
            }
            all.add(row);
        }
        if (all.size() > 5) {
            throw fail('Please answer the tax residency questions.');
        }
        CoinitBankController.checkResidencies(usPerson, all);
        List<Map<String, String>> others = new List<Map<String, String>>();
        for (CoinitBankController.TaxResidency row : rows) {
            Map<String, String> other = stored(row);
            other.put('country', CoinitBankController.countryName(row.country));
            others.add(other);
        }
        answers.put('usPerson', usPerson);
        answers.put('others', others);
        applicant.Application_Answers__c = JSON.serialize(answers);
        reached(applicant, 5);
        save(applicant);
    }

    /** Opens an application from its link or the browser's copy. */
    @AuraEnabled
    public static Saved resume(String reference, String code) {
        Lead applicant = find(reference, code);
        if (applicant != null && applicant.Application_Status__c != OPEN) {
            Saved done = new Saved();
            done.reference = applicant.Application_Ref__c;
            done.submitted = true;
            return done;
        }
        if (applicant == null || applicant.IsConverted) {
            throw fail(NO_MATCH);
        }
        return view(applicant);
    }

    /** A signed-in customer's own latest unfinished application, with a new code. Never for guests. */
    @AuraEnabled
    public static Saved resumeMine() {
        if (UserInfo.getUserType() == 'Guest') {
            return null;
        }
        List<Lead> mine = [
            SELECT Id, FirstName, LastName, Email, MobilePhone, ID_Number__c, Is_WhatsApp__c, WhatsApp_Consent__c,
                Application_Ref__c, Application_Account_Type__c, Application_Step__c, Application_Answers__c,
                Home_Street__c, Home_Suburb__c, Home_City__c, Home_Province__c, Home_Postal_Code__c
            FROM Lead
            WHERE CreatedById = :UserInfo.getUserId() AND Application_Status__c = :OPEN AND IsConverted = false
            WITH SYSTEM_MODE
            ORDER BY Application_Saved_At__c DESC NULLS LAST
            LIMIT 1
        ];
        if (mine.isEmpty()) {
            return null;
        }
        String code = newCode();
        // Only the code changes: opening an application does not extend how long it is kept.
        update as system new Lead(Id = mine[0].Id, Resume_Code_Hash__c = hash(code));
        Saved result = view(mine[0]);
        result.resumeCode = code;
        return result;
    }

    /** The final screen. Updates the same Lead; never creates a second one. */
    @AuraEnabled
    public static String submit(String reference, String code, Boolean usPerson, String residenciesJson, Boolean declared) {
        // Lock the row, then read it again: of two submits at once, the second finds it already submitted.
        Id leadId = requireOpen(reference, code).Id;
        List<Lead> locked = [SELECT Id FROM Lead WHERE Id = :leadId WITH SYSTEM_MODE FOR UPDATE];
        Lead applicant = requireOpen(reference, code);
        List<CoinitBankController.TaxResidency> rows = CoinitBankController.parseResidencies(residenciesJson);
        CoinitBankController.checkDeclaration(usPerson, rows, declared);
        if (String.isBlank(applicant.FirstName) || String.isBlank(applicant.Email)
                || !CoinitBankController.isAccountType(applicant.Application_Account_Type__c)) {
            throw fail('Please complete every field.');
        }
        if (String.isBlank(applicant.Home_Street__c) || String.isBlank(applicant.Home_Suburb__c) || String.isBlank(applicant.Home_City__c)
                || String.isBlank(applicant.Home_Province__c) || String.isBlank(applicant.Home_Postal_Code__c)) {
            throw fail('Please complete your address.');
        }
        CoinitBankController.checkIdNumber(applicant.ID_Number__c);
        CoinitBankController.checkMobile(applicant.MobilePhone);
        CoinitBankController.TaxAnswer tax = CoinitBankController.checkResidencies(usPerson, rows);
        applicant.US_Person__c = usPerson;
        applicant.Tax_Residencies__c = tax.lines;
        applicant.Tax_Review_Required__c = usPerson || tax.foreign;
        applicant.Tax_Declared_At__c = System.now();
        applicant.Tax_Declaration_Version__c = CoinitBankController.DECLARATION_VERSION;
        applicant.Application_Status__c = SUBMITTED;
        applicant.Status = SUBMITTED;
        // The Application Form is made by the flow CoinIT Create Application Form when the status becomes Submitted.
        // A failure there is logged on the Lead and never stops the submission.
        try {
            save(applicant);
        } catch (Exception e) {
            throw couldNotSave();
        }
        return applicant.Application_Ref__c;
    }

    // Validates screen 1 and copies it onto the Lead.
    private static void aboutYou(Lead applicant, String firstName, String lastName, String email, String mobile, String idNumber,
            String accountType, Boolean isWhatsApp, Boolean whatsAppConsent) {
        if (String.isBlank(firstName) || String.isBlank(lastName) || String.isBlank(email) || !email.contains('@')
                || !CoinitBankController.isAccountType(accountType)) {
            throw fail('Please complete every field.');
        }
        if (String.isNotBlank(idNumber) || String.isBlank(applicant.ID_Number__c)) {
            applicant.ID_Number__c = CoinitBankController.checkIdNumber(idNumber);
        }
        String mobileNumber = CoinitBankController.checkMobile(mobile);
        // Permission only counts when the number is on WhatsApp and the box is ticked. It is for one number.
        Boolean consent = isWhatsApp == true && whatsAppConsent == true;
        if (!consent) {
            applicant.WhatsApp_Consent_At__c = null;
            applicant.WhatsApp_Consent_Version__c = null;
        } else if (applicant.WhatsApp_Consent__c != true || applicant.MobilePhone != mobileNumber) {
            applicant.WhatsApp_Consent_At__c = System.now();
            applicant.WhatsApp_Consent_Version__c = CoinitBankController.WHATSAPP_VERSION;
        }
        applicant.WhatsApp_Consent__c = consent;
        applicant.Is_WhatsApp__c = isWhatsApp == true;
        applicant.MobilePhone = mobileNumber;
        applicant.FirstName = firstName.trim().left(40);
        applicant.LastName = lastName.trim().left(80);
        applicant.Email = email.trim();
        applicant.Company = (firstName.trim() + ' ' + lastName.trim()).left(255);
        applicant.Description = 'CoinIT demo application: ' + accountType + ' account';
        applicant.Application_Account_Type__c = accountType;
        applicant.Application_Saved_At__c = System.now();
    }

    // What is kept for one country: the masked number, or the reason there is none.
    private static Map<String, String> stored(CoinitBankController.TaxResidency row) {
        Map<String, String> answer = new Map<String, String>();
        String taxNumber = row.taxNumber?.trim();
        if (String.isNotBlank(taxNumber)) {
            // Only the masked number from the lookup is ever kept.
            if (!taxNumber.startsWith('****')) {
                throw fail('Please look up your tax number again.');
            }
            answer.put('taxNumber', taxNumber.left(60));
        } else {
            answer.put('noTinReason', row.noTinReason);
            if (String.isNotBlank(row.explanation)) {
                answer.put('explanation', row.explanation.trim().left(200));
            }
        }
        return answer;
    }

    private static Map<String, Object> answersOf(Lead applicant) {
        try {
            if (String.isNotBlank(applicant.Application_Answers__c)) {
                return (Map<String, Object>) JSON.deserializeUntyped(applicant.Application_Answers__c);
            }
        } catch (Exception e) {
            // Answers we cannot read are asked for again.
        }
        return new Map<String, Object>();
    }

    // Saving an earlier screen again never moves the application back.
    private static void reached(Lead applicant, Integer step) {
        Integer current = applicant.Application_Step__c == null ? 1 : applicant.Application_Step__c.intValue();
        applicant.Application_Step__c = Math.max(current, step);
    }

    // The application this reference and code belong to, whatever its status, or null.
    private static Lead find(String reference, String code) {
        if (String.isBlank(reference) || String.isBlank(code)) {
            return null;
        }
        List<Lead> found = [
            SELECT Id, IsConverted, FirstName, LastName, Email, MobilePhone, ID_Number__c, Is_WhatsApp__c, WhatsApp_Consent__c,
                Application_Ref__c, Application_Status__c, Application_Account_Type__c, Application_Step__c, Application_Answers__c,
                Resume_Code_Hash__c, Home_Street__c, Home_Suburb__c, Home_City__c, Home_Province__c, Home_Postal_Code__c
            FROM Lead
            WHERE Application_Ref__c = :reference.trim() AND Application_Status__c != null
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        // equals() is case sensitive; == is not.
        return found.isEmpty() || !hash(code).equals(found[0].Resume_Code_Hash__c) ? null : found[0];
    }

    public static Lead requireOpen(String reference, String code) {
        Lead applicant = find(reference, code);
        if (applicant == null || applicant.IsConverted || applicant.Application_Status__c != OPEN) {
            throw fail(NO_MATCH);
        }
        return applicant;
    }

    private static Saved view(Lead applicant) {
        Saved v = new Saved();
        v.reference = applicant.Application_Ref__c;
        v.firstName = applicant.FirstName;
        v.lastName = applicant.LastName;
        v.email = applicant.Email;
        v.mobile = applicant.MobilePhone;
        v.accountType = applicant.Application_Account_Type__c;
        v.isWhatsApp = applicant.Is_WhatsApp__c;
        v.whatsAppConsent = applicant.WhatsApp_Consent__c;
        v.maskedId = CoinitIdNumber.mask(applicant.ID_Number__c);
        v.step = applicant.Application_Step__c == null ? 1 : applicant.Application_Step__c.intValue();
        v.southAfricanTaxJson = applicant.Application_Answers__c;
        v.street = applicant.Home_Street__c;
        v.suburb = applicant.Home_Suburb__c;
        v.city = applicant.Home_City__c;
        v.province = applicant.Home_Province__c;
        v.postalCode = applicant.Home_Postal_Code__c;
        Map<String, Object> answers = answersOf(applicant);
        v.usPerson = (Boolean) answers.get('usPerson');
        if (v.usPerson != null) {
            v.otherTaxJson = JSON.serialize(answers.get('others'));
        }
        // The review needs the foreign tax answers.
        if (v.usPerson == null) {
            v.step = Math.min(v.step, 4);
        }
        // An application saved before the address screen existed goes back to it.
        if (String.isBlank(v.street)) {
            v.step = Math.min(v.step, 2);
        }
        return v;
    }

    private static void save(Lead applicant) {
        applicant.Application_Saved_At__c = System.now();
        try {
            update as system applicant;
        } catch (DmlException e) {
            throw couldNotSave();
        }
    }

    private static String newCode() {
        return EncodingUtil.convertToHex(Crypto.generateAesKey(256));
    }

    private static String hash(String code) {
        return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(code)));
    }

    private static AuraHandledException couldNotSave() {
        return fail('We could not save your application. Please check your details and try again.');
    }

    private static AuraHandledException fail(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}
