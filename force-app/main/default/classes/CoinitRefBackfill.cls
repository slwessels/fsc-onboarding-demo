/**
 * One-off, re-runnable backfill for the KYC queue: gives every queued Application Form that has no
 * Application Reference a CI- reference, so the queue column is never blank. Only Application_Ref__c is written.
 * Uses the reference of the form's Lead when it is free, otherwise CoinitBankController.newReference() (the same format
 * as new applications), checked against every Lead and Application Form so none can clash.
 * run(false) is a dry run: it counts and changes nothing. The test applications AF-00000965 and AF-00000966 are never touched.
 */
public with sharing class CoinitRefBackfill {
    @TestVisible
    private static final Set<String> PROTECTED_NAMES = new Set<String>{'AF-00000965', 'AF-00000966'};

    public static Map<String, Integer> run(Boolean apply) {
        List<ApplicationForm> forms = [
            SELECT Id, Name, LeadId, Lead.Application_Ref__c
            FROM ApplicationForm
            WHERE Stage IN ('Submitted', 'In Review', 'On Hold') AND UsageType = 'DepositOrigination'
              AND Application_Ref__c = null AND Name NOT IN :PROTECTED_NAMES
            ORDER BY Name
        ];
        Set<String> formRefs = new Set<String>();
        for (ApplicationForm f : [SELECT Application_Ref__c FROM ApplicationForm WHERE Application_Ref__c != null]) {
            formRefs.add(f.Application_Ref__c.toUpperCase());
        }
        Set<String> leadRefs = new Set<String>();
        for (Lead l : [SELECT Application_Ref__c FROM Lead WHERE Application_Ref__c != null]) {
            leadRefs.add(l.Application_Ref__c.toUpperCase());
        }
        Integer fromLead = 0;
        List<ApplicationForm> changes = new List<ApplicationForm>();
        for (ApplicationForm f : forms) {
            String ref = f.LeadId == null ? null : f.Lead.Application_Ref__c;
            if (ref != null && !formRefs.contains(ref.toUpperCase())) {
                fromLead++;
            } else {
                ref = null;
                for (Integer guard = 0; guard < 50 && ref == null; guard++) {
                    String candidate = CoinitBankController.newReference();
                    if (!formRefs.contains(candidate.toUpperCase()) && !leadRefs.contains(candidate.toUpperCase())) {
                        ref = candidate;
                    }
                }
                if (ref == null) {
                    continue;
                }
            }
            formRefs.add(ref.toUpperCase());
            changes.add(new ApplicationForm(Id = f.Id, Application_Ref__c = ref));
        }
        if (apply && !changes.isEmpty()) {
            update changes;
        }
        return new Map<String, Integer>{
            'candidates' => forms.size(),
            'changed' => apply ? changes.size() : 0,
            'wouldChange' => changes.size(),
            'fromLead' => fromLead
        };
    }
}
