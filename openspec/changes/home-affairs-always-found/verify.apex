// Read only: prints the ID check result for AF-00000976 to AF-00000980. Changes nothing. No names, ID numbers or addresses are printed.
// After deploy: sf apex run -f openspec/changes/home-affairs-always-found/verify.apex -o fsc-demo
// Expect for each: ticks 6 of 6, address match, matches true.
for (ApplicationForm f : [SELECT Id, Name FROM ApplicationForm WHERE Name >= 'AF-00000976' AND Name <= 'AF-00000980' ORDER BY Name]) {
    CoinitIdCheckController.View v = CoinitIdCheckController.getView(f.Id);
    Integer ticks = 0;
    for (CoinitIdCheckController.Row r : v.rows) {
        ticks += r.result == 'match' ? 1 : 0;
    }
    System.debug('CHECK ' + f.Name + ' | ' + v.verdict + ' | ticks ' + ticks + ' of ' + v.rows.size() + ' | address ' + v.addressResult + ' | matches ' + v.matches);
}
