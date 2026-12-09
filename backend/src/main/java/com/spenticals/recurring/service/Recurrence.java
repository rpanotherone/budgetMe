package com.spenticals.recurring.service;

import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.List;

/**
 * Dates of a repeating entry. Same rule as the app (frontend {@code recurrence.dart}): months and years keep the START
 * day and fall back to the last day of a shorter month, so a rule starting on the 31st never drifts.
 */
public final class Recurrence {

    /** Most entries made for one rule in one run; a rule left alone for years catches up over several runs. */
    public static final int MAX_CATCH_UP = 500;

    private Recurrence() {
    }

    public enum Frequency { DAILY, WEEKLY, MONTHLY, YEARLY }

    public static LocalDate occurrence(LocalDate start, Frequency f, int n) {
        return switch (f) {
            case DAILY -> start.plusDays(n);
            case WEEKLY -> start.plusWeeks(n);
            case MONTHLY -> clamp(YearMonth.from(start).plusMonths(n), start.getDayOfMonth());
            case YEARLY -> clamp(YearMonth.from(start).plusYears(n), start.getDayOfMonth());
        };
    }

    private static LocalDate clamp(YearMonth month, int day) {
        return month.atDay(Math.min(day, month.lengthOfMonth()));
    }

    /** Days due on or before {@code today}, after {@code lastCreated} (may be null), not after {@code end}. */
    public static List<LocalDate> due(LocalDate start, Frequency f, LocalDate today, LocalDate lastCreated,
            LocalDate end) {
        List<LocalDate> out = new ArrayList<>();
        for (int n = 0; out.size() < MAX_CATCH_UP; n++) {
            LocalDate d = occurrence(start, f, n);
            if (d.isAfter(today) || (end != null && d.isAfter(end))) {
                break;
            }
            if (lastCreated != null && !d.isAfter(lastCreated)) {
                continue;
            }
            out.add(d);
        }
        return out;
    }
}
