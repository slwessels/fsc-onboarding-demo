/**
 * Reads a South African ID number: YYMMDD SSSS C A Z (Z is a Luhn check digit). Demo numbers only.
 * `valid` is the stricter check used by the simulated Home Affairs record. It never stops an application.
 */
public with sharing class CoinitIdNumber {
    public Boolean valid = false;
    public Date birthDate;
    public String gender;
    public String citizenship;
    public Integer sequence;

    public static CoinitIdNumber parse(String raw) {
        CoinitIdNumber r = new CoinitIdNumber();
        String id = raw == null ? '' : raw.replaceAll('\\s', '');
        if (!Pattern.matches('\\d{13}', id) || !luhnOk(id)) {
            return r;
        }
        Integer yy = Integer.valueOf(id.substring(0, 2));
        Integer mm = Integer.valueOf(id.substring(2, 4));
        Integer dd = Integer.valueOf(id.substring(4, 6));
        Integer thisYy = Math.mod(Date.today().year(), 100);
        Integer year = (yy > thisYy ? 1900 : 2000) + yy;
        if (mm < 1 || mm > 12 || dd < 1 || dd > Date.daysInMonth(year, mm)) {
            return r;
        }
        r.birthDate = Date.newInstance(year, mm, dd);
        r.sequence = Integer.valueOf(id.substring(6, 10));
        r.gender = r.sequence < 5000 ? 'Female' : 'Male';
        String c = id.substring(10, 11);
        r.citizenship = c == '0' ? 'South African citizen' : (c == '1' ? 'Permanent resident' : null);
        r.valid = r.citizenship != null;
        return r;
    }

    private static Boolean luhnOk(String id) {
        Integer total = 0;
        for (Integer i = 0; i < 13; i++) {
            Integer n = Integer.valueOf(id.substring(12 - i, 13 - i));
            if (Math.mod(i, 2) == 1) {
                n = n * 2;
                if (n > 9) {
                    n = n - 9;
                }
            }
            total += n;
        }
        return Math.mod(total, 10) == 0;
    }

    /** 9004129999085 becomes ******9085, so screens and logs never show the full number. */
    public static String mask(String id) {
        return String.isBlank(id) || id.length() < 4 ? '' : '*********' + id.right(4);
    }
}
