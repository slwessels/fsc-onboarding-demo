/**
 * Simulated addresses for the demo. Nothing here calls outside, and every street and suburb is invented.
 * lookup() is "where am I": it takes no input on purpose, so the customer's position can never reach the server.
 * read() is the address "on" a proof of address. Nothing is read from the file: it echoes what the customer
 * typed, unless the file name contains "mismatch".
 */
public with sharing class CoinitAddressMock {
    public class Address {
        @AuraEnabled public String street;
        @AuraEnabled public String suburb;
        @AuraEnabled public String city;
        @AuraEnabled public String province;
        @AuraEnabled public String postalCode;
        @AuraEnabled public Boolean simulated = true;
    }

    @TestVisible private static final String NOT_TYPED = '12 Example Street, Demo Park, Sampleton, 0001';
    @TestVisible private static final String MISMATCH = '98 Placeholder Road, Mockville, Testburg, 0002';
    private static final List<String> PARTS = new List<String>{ 'street', 'suburb', 'city', 'province', 'postalCode' };

    private static final List<List<String>> MADE_UP = new List<List<String>>{
        new List<String>{ '14 Copperleaf Crescent', 'Quillbrook', 'Johannesburg', 'Gauteng', '2999' },
        new List<String>{ '7 Lanternfish Road', 'Mistvale Heights', 'Cape Town', 'Western Cape', '7999' },
        new List<String>{ '22 Marulamist Avenue', 'Pebblecrest', 'Durban', 'KwaZulu-Natal', '4999' },
        new List<String>{ '5 Windmallow Street', 'Amberkloof', 'Bloemfontein', 'Free State', '9399' }
    };

    @AuraEnabled
    public static Address lookup() {
        List<String> pick = MADE_UP[Math.mod(Math.abs(Crypto.getRandomInteger()), MADE_UP.size())];
        Address result = new Address();
        result.street = pick[0];
        result.suburb = pick[1];
        result.city = pick[2];
        result.province = pick[3];
        result.postalCode = pick[4];
        return result;
    }

    /** True for the stand-in read() gives when nothing was typed: it must never be kept as a real read. */
    public static Boolean isPlaceholder(String read) {
        return read == NOT_TYPED;
    }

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
