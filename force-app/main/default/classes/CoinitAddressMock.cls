/**
 * Simulated "where am I" address lookup for the demo. It takes no input on purpose, so the customer's position
 * can never reach the server, and it calls nothing outside. Every street and suburb here is invented.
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
}
