package com.spenticals.recurring;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.recurring.service.Recurrence;
import com.spenticals.recurring.service.Recurrence.Frequency;
import java.time.LocalDate;
import java.util.List;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;

/** The same expected dates as the app's recurrence_test.dart: both sides must agree on every day. */
class RecurrenceTest {

    private static List<String> first(LocalDate start, Frequency f, int count) {
        return IntStream.range(0, count).mapToObj(n -> Recurrence.occurrence(start, f, n).toString()).toList();
    }

    @Test
    void monthlyOnThe31stKeepsItsDayAndClamps() {
        assertThat(first(LocalDate.of(2026, 1, 31), Frequency.MONTHLY, 5))
                .containsExactly("2026-01-31", "2026-02-28", "2026-03-31", "2026-04-30", "2026-05-31");
    }

    @Test
    void monthlyCrossesTheYearAndALeapFebruary() {
        assertThat(first(LocalDate.of(2027, 11, 30), Frequency.MONTHLY, 5))
                .containsExactly("2027-11-30", "2027-12-30", "2028-01-30", "2028-02-29", "2028-03-30");
    }

    @Test
    void yearlyOn29February() {
        assertThat(first(LocalDate.of(2024, 2, 29), Frequency.YEARLY, 3))
                .containsExactly("2024-02-29", "2025-02-28", "2026-02-28");
    }

    @Test
    void weeklyAndDaily() {
        assertThat(Recurrence.occurrence(LocalDate.of(2026, 12, 28), Frequency.WEEKLY, 1).toString())
                .isEqualTo("2027-01-04");
        assertThat(Recurrence.occurrence(LocalDate.of(2026, 12, 28), Frequency.DAILY, 5).toString())
                .isEqualTo("2027-01-02");
    }

    @Test
    void catchUpAndEnd() {
        LocalDate s = LocalDate.of(2026, 1, 31);
        var due = Recurrence.due(s, Frequency.MONTHLY, LocalDate.of(2026, 4, 30), null, null);
        assertThat(due.stream().map(LocalDate::toString).toList())
                .containsExactly("2026-01-31", "2026-02-28", "2026-03-31", "2026-04-30");
        assertThat(Recurrence.due(s, Frequency.MONTHLY, LocalDate.of(2026, 4, 30), due.get(3), null)).isEmpty();
        assertThat(Recurrence.due(LocalDate.of(2027, 1, 1), Frequency.DAILY, LocalDate.of(2026, 12, 1), null, null))
                .isEmpty();
        assertThat(Recurrence.due(LocalDate.of(2026, 1, 1), Frequency.MONTHLY, LocalDate.of(2026, 12, 1), null,
                LocalDate.of(2026, 3, 1))).hasSize(3);
    }

    @Test
    void catchUpIsCapped() {
        assertThat(Recurrence.due(LocalDate.of(2020, 1, 1), Frequency.DAILY, LocalDate.of(2026, 1, 1), null, null))
                .hasSize(Recurrence.MAX_CATCH_UP);
    }
}
