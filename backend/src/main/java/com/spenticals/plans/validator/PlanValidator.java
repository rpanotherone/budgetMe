package com.spenticals.plans.validator;

import com.spenticals.common.enums.PeriodType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.text.NameRules;
import java.math.BigDecimal;
import java.time.YearMonth;
import java.time.format.TextStyle;
import java.util.Locale;
import org.springframework.stereotype.Component;

/** Input rules of the plans module that are not plain bean-validation annotations. */
@Component
public class PlanValidator {

    public static final int MIN_YEAR = 2020;
    public static final int MAX_YEAR = 2100;
    public static final String CURRENCY = "INR";
    public static final BigDecimal MAX_TOTAL = new BigDecimal("100000000.00"); // 10 crore

    public static final String PERIOD_TYPE_MESSAGE = "Only MONTHLY plans are supported";
    public static final String CURRENCY_MESSAGE = "Only INR is supported";
    public static final String MONTH_RANGE_MESSAGE =
            "year and month must be between " + MIN_YEAR + "-01 and " + MAX_YEAR + "-12";
    public static final String MONTH_FORMAT_MESSAGE = "month must look like YYYY-MM (for example 2026-11)";
    public static final String TOTAL_NEGATIVE_MESSAGE = "totalAmount must not be negative";
    public static final String TOTAL_DECIMALS_MESSAGE = "totalAmount can have at most 2 decimal places";
    public static final String TOTAL_MAX_MESSAGE = "totalAmount must not be more than " + MAX_TOTAL.toPlainString();

    /** Null means MONTHLY; anything else than MONTHLY (any case) is a 400. */
    public PeriodType validatePeriodType(String raw) {
        if (raw == null || raw.isBlank() || PeriodType.MONTHLY.name().equalsIgnoreCase(raw.trim())) {
            return PeriodType.MONTHLY;
        }
        throw new BadRequestException(PERIOD_TYPE_MESSAGE);
    }

    /** Null means INR; anything else than INR (any case) is a 400. Returns "INR". */
    public String validateCurrency(String raw) {
        if (raw == null || raw.isBlank() || CURRENCY.equalsIgnoreCase(raw.trim())) {
            return CURRENCY;
        }
        throw new BadRequestException(CURRENCY_MESSAGE);
    }

    public YearMonth validateMonth(int year, int month) {
        if (year < MIN_YEAR || year > MAX_YEAR || month < 1 || month > 12) {
            throw new BadRequestException(MONTH_RANGE_MESSAGE);
        }
        return YearMonth.of(year, month);
    }

    /** The {@code ?month=YYYY-MM} query parameter. */
    public YearMonth parseMonth(String raw) {
        if (raw == null || !raw.trim().matches("\\d{4}-\\d{2}")) {
            throw new BadRequestException(MONTH_FORMAT_MESSAGE);
        }
        String[] parts = raw.trim().split("-");
        return validateMonth(Integer.parseInt(parts[0]), Integer.parseInt(parts[1]));
    }

    public String normalizeName(String raw) {
        return NameRules.normalize(raw, "name");
    }

    /** "November 2026 budget". */
    public static String defaultName(YearMonth ym) {
        return ym.getMonth().getDisplayName(TextStyle.FULL, Locale.ENGLISH) + " " + ym.getYear() + " budget";
    }

    /** 0 to 10 crore, at most 2 decimals; returned with scale 2. */
    public BigDecimal validateTotal(BigDecimal raw) {
        if (raw == null) {
            throw new BadRequestException("totalAmount must not be blank");
        }
        if (raw.signum() < 0) {
            throw new BadRequestException(TOTAL_NEGATIVE_MESSAGE);
        }
        if (raw.stripTrailingZeros().scale() > 2) {
            throw new BadRequestException(TOTAL_DECIMALS_MESSAGE);
        }
        BigDecimal scaled = raw.setScale(2);
        if (scaled.compareTo(MAX_TOTAL) > 0) {
            throw new BadRequestException(TOTAL_MAX_MESSAGE);
        }
        return scaled;
    }
}
