/**
 * MOCK of a Home Affairs population register lookup. Nothing leaves Salesforce and nobody real is looked up.
 * Every ID value that is not blank is found, also with an impossible date or the wrong length (see CoinitIdNumber.lenient).
 * Date of birth, gender and citizenship are read from the ID number itself. The names are taken from what the
 * applicant typed, except for demo numbers with a special sequence: 9998 returns a different surname,
 * 9997 returns a "deceased" marker. The portrait is a drawn placeholder, not a photograph of a person.
 */
public with sharing class CoinitHomeAffairsMock {
    public class Record {
        @AuraEnabled public String status;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public Date birthDate;
        @AuraEnabled public String gender;
        @AuraEnabled public String citizenship;
        @AuraEnabled public Boolean deceased = false;
        @AuraEnabled public String portrait;
        @AuraEnabled public String source = 'Home Affairs population register (simulated)';
        @AuraEnabled public String note = 'Simulated response. No real service was called and no real person was looked up.';
    }

    public static Record lookup(String idNumber, String givenFirst, String givenLast) {
        Record r = new Record();
        CoinitIdNumber id = CoinitIdNumber.lenient(idNumber);
        if (!id.valid) {
            r.status = 'Not found';
            return r;
        }
        r.status = 'Found';
        r.birthDate = id.birthDate;
        r.gender = id.gender;
        r.citizenship = id.citizenship;
        r.firstName = givenFirst;
        r.lastName = givenLast;
        if (id.sequence == 9998) {
            r.lastName = String.isBlank(givenLast) ? 'Dlamini' : givenLast + '-Dlamini';
        }
        if (id.sequence == 9997) {
            r.deceased = true;
        }
        r.portrait = portrait(r.firstName, r.lastName, r.gender);
        return r;
    }

    /** A flat drawn avatar as an SVG data address. Contains no personal data beyond the initials. */
    private static String portrait(String first, String last, String gender) {
        String initials = ((String.isBlank(first) ? '' : first.left(1)) + (String.isBlank(last) ? '' : last.left(1))).toUpperCase();
        String bg = gender == 'Female' ? '#c7d2fe' : '#a7f3d0';
        String svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 250"><rect width="200" height="250" fill="' + bg + '"/>'
            + '<circle cx="100" cy="95" r="45" fill="#64748b"/><path d="M20 250c0-60 36-95 80-95s80 35 80 95z" fill="#64748b"/>'
            + '<text x="100" y="108" text-anchor="middle" font-family="Arial" font-size="38" font-weight="700" fill="#f8fafc">' + initials.escapeHtml4() + '</text></svg>';
        return 'data:image/svg+xml;base64,' + EncodingUtil.base64Encode(Blob.valueOf(svg));
    }
}
