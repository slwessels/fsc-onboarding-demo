# Destructive change: remove the unused draft feature

Removes `Application_Draft__c` (and its one made-up demo record, `thandi.demo@example.com`), `CoinitDraftController`,
`CoinitDraftController_Test` and the permission set `CoinIT_Bank_Drafts`. Nothing live calls them.

Supervisor, after the normal deploy of `dev`:

    # the permission set and classes first, then the object, in one deploy
    sf project deploy start -o fsc-demo --manifest destructive/package.xml --post-destructive-changes destructive/destructiveChanges.xml --test-level NoTestRun --wait 30

First run the same line with `--dry-run` to check. Remove the old assignments of the permission set first if the deploy complains
(`scripts/5-assign-drafts.apex` is gone, so assignments for demo users may remain; delete them in Setup or with
`DELETE [SELECT Id FROM PermissionSetAssignment WHERE PermissionSet.Name='CoinIT_Bank_Drafts']`).
Not part of `scripts/validate.sh`: it does not name the removed items.
