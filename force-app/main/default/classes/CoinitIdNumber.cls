/**
 * Reads a South African ID number: YYMMDD SSSS C A Z. Demo numbers only.
 * `valid` means 13 digits with a real date: the simulated Home Affairs register has a record for it. The check digit (Z)
 * is not tested, and an unknown citizenship digit (C) reads as "Not stated". It never stops an application.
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
        if (!Pattern.matches('\\d{13}', id)) {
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
        r.citizenship = c == '0' ? 'South African citizen' : (c == '1' ? 'Permanent resident' : 'Not stated');
        r.valid = true;
        return r;
    }

    /** 9004129999085 becomes ******9085, so screens and logs never show the full number. */
    public static String mask(String id) {
        return String.isBlank(id) || id.length() < 4 ? '' : '*********' + id.right(4);
    }
}
