// Made-up customers for the Ready to invest tab. Safe to run again: it deletes and rebuilds only person accounts whose
// email starts zzdemo.ready. (with their forms, Cases and financial accounts). Expect 7 ready, 2 with an open issue, longest wait 41 days.
Integer n = CoinitReadySeed.run();
System.debug('Seeded ' + n + ' demo customers.');
