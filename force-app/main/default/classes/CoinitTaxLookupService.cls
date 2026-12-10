/**
 * MOCK tax lookup. Stands in for a tax authority service (for example SARS eFiling) in the demo.
 * Nothing leaves Salesforce and no real tax number exists: the digits are made up from the email and country.
 * It never returns a full number, only a masked one. An email starting with "nomatch" shows the not-found path.
 */
public with sharing class CoinitTaxLookupService {
    public class Result {
        @AuraEnabled public String requestId;
        @AuraEnabled public String source;
        @AuraEnabled public String country;
        @AuraEnabled public String status;
        @AuraEnabled public String maskedTaxNumber;
        @AuraEnabled public String confidence;
        @AuraEnabled public String requestJson;
        @AuraEnabled public String responseJson;
    }

    @AuraEnabled
    public static Result lookup(String country, String email, Boolean consent) {
        if (consent != true) {
            throw fail('Please give your permission first.');
        }
        if (String.isBlank(country) || String.isBlank(email) || !email.contains('@')) {
            throw fail('Please enter your email and country first.');
        }
        String place = country.trim().left(60);
        String address = email.trim().toLowerCase();
        Result r = new Result();
        r.country = place;
        r.requestId = 'L-' + EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(address + place + String.valueOf(System.now().getTime())))).left(6).toUpperCase();
        r.source = sourceFor(place);
        Boolean found = !address.startsWith('nomatch');
        r.status = found ? 'Found' : 'Not found';
        r.confidence = found ? 'High' : 'None';
        r.maskedTaxNumber = found ? '******' + lastFour(address + '|' + place.toLowerCase()) : null;
        r.requestJson = JSON.serializePretty(new Map<String, Object>{
            'requestId' => r.requestId,
            'service' => r.source,
            'country' => place,
            'applicant' => maskEmail(address),
            'consentGiven' => true,
            'consentAt' => System.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\''),
            'purpose' => 'FATCA/CRS tax residency check'
        });
        Map<String, Object> response = new Map<String, Object>{ 'requestId' => r.requestId, 'status' => r.status, 'matchConfidence' => r.confidence };
        if (found) {
            response.put('taxNumber', r.maskedTaxNumber);
        }
        response.put('note', 'Simulated response. No real service was called.');
        r.responseJson = JSON.serializePretty(response);
        return r;
    }

    private static String sourceFor(String place) {
        String p = place.toLowerCase().remove('.');
        if (p == 'south africa') {
            return 'SARS eFiling (simulated)';
        }
        if (p == 'us' || p == 'usa' || p == 'united states' || p == 'united states of america') {
            return 'IRS TIN matching (simulated)';
        }
        return 'Tax authority lookup (simulated)';
    }

    private static String maskEmail(String address) {
        Integer at = address.indexOf('@');
        return address.left(1) + '***' + address.substring(at);
    }

    private static String lastFour(String key) {
        String hex = EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(key)));
        String digits = '';
        for (Integer i = 0; i < 4; i++) {
            digits += String.valueOf(Math.mod('0123456789abcdef'.indexOf(hex.substring(i, i + 1)), 10));
        }
        return digits;
    }

    private static AuraHandledException fail(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        return e;
    }
}
