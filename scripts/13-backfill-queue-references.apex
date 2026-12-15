// One-off, safe to run again. Gives queued Application Forms with no Application Reference a CI- reference.
// Writes only Application_Ref__c. Skips forms that already have one, and AF-00000965 and AF-00000966.
// STEP 1: run as it is (DRY RUN). It only prints counts.
// STEP 2: change the next line to  Boolean apply = true;  and run again.
Boolean apply = false;
Map<String, Integer> r = CoinitRefBackfill.run(apply);
System.debug((apply ? 'APPLIED. ' : 'DRY RUN, nothing changed. ') + 'Queued forms without a reference: ' + r.get('candidates')
    + '. Would change: ' + r.get('wouldChange') + ' (' + r.get('fromLead') + ' copy the Lead reference). Changed: ' + r.get('changed') + '.');
