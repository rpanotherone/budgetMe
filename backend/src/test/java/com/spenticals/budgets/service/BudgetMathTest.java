package com.spenticals.budgets.service;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.budgets.dto.BudgetStatus;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class BudgetMathTest {

    private static BigDecimal d(String s) {
        return new BigDecimal(s);
    }

    @Test
    void percentIsSpentOverBaseTimes100WithTwoDecimalsHalfUp() {
        assertThat(BudgetMath.percent(d("0"), d("100"))).isEqualByComparingTo("0.00");
        assertThat(BudgetMath.percent(d("50"), d("200"))).isEqualByComparingTo("25.00");
        assertThat(BudgetMath.percent(d("1"), d("3"))).isEqualByComparingTo("33.33");
        assertThat(BudgetMath.percent(d("2"), d("3"))).isEqualByComparingTo("66.67");
        assertThat(BudgetMath.percent(d("150"), d("100"))).isEqualByComparingTo("150.00");
        assertThat(BudgetMath.percent(d("799.99"), d("1000"))).isEqualByComparingTo("80.00");
        assertThat(BudgetMath.percent(d("1"), d("1")).scale()).isEqualTo(2);
    }

    @Test
    void percentIsNullWhenTheBaseIsZero() {
        assertThat(BudgetMath.percent(d("0"), d("0.00"))).isNull();
        assertThat(BudgetMath.percent(d("10"), d("0"))).isNull();
    }

    @Test
    void statusIsOkBelowTheThresholdAndNearingFromTheThresholdUpToAndIncluding100() {
        for (int t : new int[] {75, 80, 90}) {
            BigDecimal exact = d("10000").multiply(BigDecimal.valueOf(t)).divide(d("100"));
            assertThat(BudgetMath.status(exact.subtract(d("0.01")), d("10000"), t)).as("below %d", t).isEqualTo(BudgetStatus.OK);
            assertThat(BudgetMath.status(exact, d("10000"), t)).as("at %d", t).isEqualTo(BudgetStatus.NEARING);
            assertThat(BudgetMath.status(exact.add(d("0.01")), d("10000"), t)).as("above %d", t).isEqualTo(BudgetStatus.NEARING);
            assertThat(BudgetMath.status(d("10000"), d("10000"), t)).as("at 100 with %d", t).isEqualTo(BudgetStatus.NEARING);
            assertThat(BudgetMath.status(d("10000.01"), d("10000"), t)).as("over with %d", t).isEqualTo(BudgetStatus.OVER);
        }
    }

    @Test
    void statusUsesExactComparisonNotTheRoundedPercent() {
        // 79.999 percent rounds to 80.00 but is below the 80 threshold
        assertThat(BudgetMath.status(d("799.99"), d("1000"), 80)).isEqualTo(BudgetStatus.OK);
        // 100.001 percent rounds to 100.00 but is OVER
        assertThat(BudgetMath.status(d("1000.01"), d("1000"), 80)).isEqualTo(BudgetStatus.OVER);
    }

    @Test
    void zeroSpendIsOkAndZeroBaseWithSpendIsOver() {
        assertThat(BudgetMath.status(d("0"), d("100"), 80)).isEqualTo(BudgetStatus.OK);
        assertThat(BudgetMath.status(d("0"), d("0"), 80)).isEqualTo(BudgetStatus.OK);
        assertThat(BudgetMath.status(d("0.01"), d("0"), 80)).isEqualTo(BudgetStatus.OVER);
    }
}
