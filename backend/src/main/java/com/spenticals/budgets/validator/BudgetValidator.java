package com.spenticals.budgets.validator;

import com.spenticals.common.exception.BadRequestException;
import java.math.BigDecimal;
import java.util.Set;
import org.springframework.stereotype.Component;

/** Input rules of the budget allocations. */
@Component
public class BudgetValidator {

    public static final BigDecimal MAX_ALLOCATION = new BigDecimal("10000000.00"); // 1 crore
    public static final int DEFAULT_THRESHOLD = 80;
    public static final Set<Integer> THRESHOLDS = Set.of(75, 80, 90);

    public static final String AMOUNT_POSITIVE_MESSAGE = "amount must be greater than 0";
    public static final String AMOUNT_DECIMALS_MESSAGE = "amount can have at most 2 decimal places";
    public static final String AMOUNT_MAX_MESSAGE = "amount must not be more than " + MAX_ALLOCATION.toPlainString();
    public static final String THRESHOLD_MESSAGE = "alertThresholdPct must be 75, 80 or 90";

    /** > 0, at most 2 decimals, at most 1 crore; returned with scale 2. */
    public BigDecimal validateAmount(BigDecimal raw) {
        if (raw == null) {
            throw new BadRequestException("amount must not be blank");
        }
        if (raw.signum() <= 0) {
            throw new BadRequestException(AMOUNT_POSITIVE_MESSAGE);
        }
        if (raw.stripTrailingZeros().scale() > 2) {
            throw new BadRequestException(AMOUNT_DECIMALS_MESSAGE);
        }
        BigDecimal scaled = raw.setScale(2);
        if (scaled.compareTo(MAX_ALLOCATION) > 0) {
            throw new BadRequestException(AMOUNT_MAX_MESSAGE);
        }
        return scaled;
    }

    /** Null stays null (the default applies); otherwise 75, 80 or 90. */
    public Integer validateThreshold(Integer raw) {
        if (raw != null && !THRESHOLDS.contains(raw)) {
            throw new BadRequestException(THRESHOLD_MESSAGE);
        }
        return raw;
    }

    public static int effectiveThreshold(Integer stored) {
        return stored == null ? DEFAULT_THRESHOLD : stored;
    }
}
