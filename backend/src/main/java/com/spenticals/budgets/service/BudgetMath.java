package com.spenticals.budgets.service;

import com.spenticals.budgets.dto.BudgetStatus;
import java.math.BigDecimal;
import java.math.RoundingMode;

/** The arithmetic of the summary, as pure functions (exact BigDecimal comparisons, never double). */
public final class BudgetMath {

    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);

    private BudgetMath() {
    }

    /** spent / base * 100 with 2 decimals (half up); null when {@code base} is 0. */
    public static BigDecimal percent(BigDecimal spent, BigDecimal base) {
        if (base.signum() == 0) {
            return null;
        }
        return spent.multiply(HUNDRED).divide(base, 2, RoundingMode.HALF_UP);
    }

    /**
     * OK below the threshold, NEARING from the threshold up to and including 100 percent, OVER above 100. Compared
     * exactly (spent * 100 against threshold * base), so 80.00 percent is NEARING at threshold 80 and 79.99 is OK.
     */
    public static BudgetStatus status(BigDecimal spent, BigDecimal base, int thresholdPct) {
        if (spent.compareTo(base) > 0) {
            return BudgetStatus.OVER;
        }
        if (spent.multiply(HUNDRED).compareTo(base.multiply(BigDecimal.valueOf(thresholdPct))) >= 0
                && spent.signum() > 0) {
            return BudgetStatus.NEARING;
        }
        return BudgetStatus.OK;
    }
}
