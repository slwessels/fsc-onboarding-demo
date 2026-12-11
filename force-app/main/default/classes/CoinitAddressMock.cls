/**
 * Simulated read of the address on a proof of address. Nothing is read from the file and nothing is called:
 * it echoes what the customer typed, unless the file name contains "mismatch". All addresses are made up.
 */
public with sharing class CoinitAddressMock {
    @TestVisible private static final String NOT_TYPED = '12 Example Street, Demo Park, Sampleton, 0001';
    @TestVisible private static final String MISMATCH = '98 Placeholder Road, Mockville, Testburg, 0002';
    private static final List<String> PARTS = new List<String>{ 'street', 'suburb', 'city', 'province', 'postalCode' };

    /** addressJson is optional JSON text: {street, suburb, city, province, postalCode}. */
    public static String read(String addressJson, String fileName) {
        if (fileName != null && fileName.containsIgnoreCase('mismatch')) {
            return MISMATCH;
        }
        List<String> typed = new List<String>();
        try {
            Map<String, Object> address = (Map<String, Object>) JSON.deserializeUntyped(addressJson);
            for (String part : PARTS) {
                String value = String.valueOf(address.get(part));
                if (String.isNotBlank(value)) {
                    typed.add(value.trim());
                }
            }
        } catch (Exception e) {
            // Nothing usable was typed.
        }
        return typed.isEmpty() ? NOT_TYPED : String.join(typed, ', ').left(255);
    }
}
