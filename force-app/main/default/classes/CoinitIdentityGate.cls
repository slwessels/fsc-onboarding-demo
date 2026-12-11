/** Called by the KYC review flow. Makes the identity result follow the ID check panel verdict and says whether approval is allowed. */
public with sharing class CoinitIdentityGate {
    public class Request {
        @InvocableVariable(label='Application Form Id' required=true)
        public Id applicationFormId;
    }

    public class Response {
        @InvocableVariable(label='Approval allowed')
        public Boolean approvalAllowed;
    }

    @InvocableMethod(label='Sync identity result with ID check' description='Sets the identity result from the ID check verdict. A mismatch blocks approval.')
    public static List<Response> sync(List<Request> requests) {
        List<Response> out = new List<Response>();
        for (Request r : requests) {
            Response resp = new Response();
            resp.approvalAllowed = apply(r.applicationFormId);
            out.add(resp);
        }
        return out;
    }

    /** Returns false when the panel shows a mismatch. A form with no Lead has no panel verdict, so nothing changes and approval is allowed. */
    public static Boolean apply(Id formId) {
        try {
            List<ApplicationForm> forms = [SELECT LeadId FROM ApplicationForm WHERE Id = :formId WITH USER_MODE LIMIT 1];
            if (forms.isEmpty()) {
                return false;
            }
            if (forms[0].LeadId == null) {
                return true;
            }
            CoinitIdCheckController.View v = CoinitIdCheckController.getView(formId);
            Boolean ok = v.hasLead != true || v.matches == true;
            if (v.hasLead == true) {
                List<PartyProfile> profiles = [SELECT Id FROM PartyProfile WHERE LeadId = :forms[0].LeadId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
                if (!profiles.isEmpty()) {
                    List<PartyIdentityVerification> ids = [SELECT Id, Result FROM PartyIdentityVerification WHERE PartyProfileId = :profiles[0].Id WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
                    String want = ok ? 'Accepted' : 'Rejected';
                    if (!ids.isEmpty() && ids[0].Result != want) {
                        ids[0].Result = want;
                        // The result is set by the panel rule, not typed by the officer, so officers need no edit right on it.
                        Database.update(ids, AccessLevel.SYSTEM_MODE);
                    }
                }
            }
            return ok;
        } catch (Exception e) {
            // Fail closed: if the check cannot run, do not allow approval.
            System.debug(LoggingLevel.ERROR, 'CoinitIdentityGate failed: ' + e.getTypeName());
            return false;
        }
    }
}
