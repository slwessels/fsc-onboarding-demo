/**
 * Reads a South African ID number: YYMMDD SSSS C A Z. Demo numbers only. It never stops an application.
 * `parse` is strict: `valid` means 13 digits with a real date. The check digit (Z) is not tested, and an unknown
 * citizenship digit (C) reads as "Not stated".
 * `lenient` is for the simulated Home Affairs register, which has a record for every ID value: `valid` means not blank.
 */
public with sharing class CoinitIdNumber {
    private static final String NOT_STATED = 'Not stated';

    public Boolean valid = false;
    public Date birthDate;
    /** Lenient read only: the date in the ID number was changed or filled in to get a real one. */
    public Boolean dateCorrected = false;
    public String gender;
    public String citizenship;
    public Integer sequence;

    public static CoinitIdNumber parse(String raw) {
        CoinitIdNumber r = new CoinitIdNumber();
        String id = raw == null ? '' : raw.replaceAll('\\s', '');
        if (!Pattern.matches('\\d{13}', id)) {
            return r;
        }
        Integer year = fullYear(Integer.valueOf(id.substring(0, 2)));
        Integer mm = Integer.valueOf(id.substring(2, 4));
        Integer dd = Integer.valueOf(id.substring(4, 6));
        if (mm < 1 || mm > 12 || dd < 1 || dd > Date.daysInMonth(year, mm)) {
            return r;
        }
        r.birthDate = Date.newInstance(year, mm, dd);
        r.readAfterDate(id);
        r.valid = true;
        return r;
    }

    /**
     * Reads what it can from any value that is not blank: digits only, the first 13. Month and day move to the nearest
     * real one, a missing month or day is 1, and no year at all is 1 January 1990. What cannot be read is "Not stated".
     */
    public static CoinitIdNumber lenient(String raw) {
        CoinitIdNumber r = new CoinitIdNumber();
        if (String.isBlank(raw)) {
            return r;
        }
        String id = raw.replaceAll('[^0-9]', '').left(13);
        Integer yy = part(id, 0, 2);
        Integer mm = part(id, 2, 4);
        Integer dd = part(id, 4, 6);
        Integer year = yy == null ? 1990 : fullYear(yy);
        Integer month = mm == null ? 1 : Math.min(Math.max(mm, 1), 12);
        Integer day = dd == null ? 1 : Math.min(Math.max(dd, 1), Date.daysInMonth(year, month));
        r.birthDate = Date.newInstance(year, month, day);
        r.dateCorrected = yy == null || mm != month || dd != day;
        r.readAfterDate(id);
        r.valid = true;
        return r;
    }

    private void readAfterDate(String id) {
        sequence = part(id, 6, 10);
        gender = sequence == null ? NOT_STATED : (sequence < 5000 ? 'Female' : 'Male');
        Integer c = part(id, 10, 11);
        citizenship = c == 0 ? 'South African citizen' : (c == 1 ? 'Permanent resident' : NOT_STATED);
    }

    /** The digits from start up to stop as a number, or null when the ID number ends before that. */
    private static Integer part(String id, Integer start, Integer stop) {
        return id.length() < stop ? null : Integer.valueOf(id.substring(start, stop));
    }

    private static Integer fullYear(Integer yy) {
        return (yy > Math.mod(Date.today().year(), 100) ? 1900 : 2000) + yy;
    }

    /**
     * 9004129999085 becomes *********9085, so screens and logs never show the full number.
     * A value of 4 characters or fewer shows as asterisks only: its last 4 would be all of it.
     */
    public static String mask(String id) {
        return String.isBlank(id) ? '' : '*********' + (id.length() > 4 ? id.right(4) : '');
    }
}
