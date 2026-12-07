package com.spenticals.plans.validator;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.enums.PeriodType;
import com.spenticals.common.exception.BadRequestException;
import java.math.BigDecimal;
import java.time.YearMonth;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

class PlanValidatorTest {

    private final PlanValidator v = new PlanValidator();

    @Test
    void periodTypeDefaultsToMonthlyAndRejectsEverythingElse() {
        assertThat(v.validatePeriodType(null)).isEqualTo(PeriodType.MONTHLY);
        assertThat(v.validatePeriodType("  ")).isEqualTo(PeriodType.MONTHLY);
        assertThat(v.validatePeriodType("monthly")).isEqualTo(PeriodType.MONTHLY);
        assertThat(v.validatePeriodType(" MONTHLY ")).isEqualTo(PeriodType.MONTHLY);
        for (String bad : new String[] {"YEARLY", "CUSTOM", "WEEKLY", "x"}) {
            assertThatThrownBy(() -> v.validatePeriodType(bad)).isInstanceOf(BadRequestException.class)
                    .hasMessage(PlanValidator.PERIOD_TYPE_MESSAGE);
        }
    }

    @Test
    void currencyDefaultsToInrAndRejectsEverythingElse() {
        assertThat(v.validateCurrency(null)).isEqualTo("INR");
        assertThat(v.validateCurrency("inr")).isEqualTo("INR");
        assertThatThrownBy(() -> v.validateCurrency("USD")).isInstanceOf(BadRequestException.class)
                .hasMessage(PlanValidator.CURRENCY_MESSAGE);
    }

    @Test
    void monthRangeIs2020JanuaryTo2100December() {
        assertThat(v.validateMonth(2020, 1)).isEqualTo(YearMonth.of(2020, 1));
        assertThat(v.validateMonth(2100, 12)).isEqualTo(YearMonth.of(2100, 12));
        assertThat(v.validateMonth(2026, 11)).isEqualTo(YearMonth.of(2026, 11));
        int[][] bad = {{2019, 12}, {2101, 1}, {2026, 0}, {2026, 13}, {2026, -1}, {0, 1}};
        for (int[] b : bad) {
            assertThatThrownBy(() -> v.validateMonth(b[0], b[1])).isInstanceOf(BadRequestException.class)
                    .hasMessage(PlanValidator.MONTH_RANGE_MESSAGE);
        }
    }

    @Test
    void monthQueryParameterMustBeYyyyMm() {
        assertThat(v.parseMonth("2026-11")).isEqualTo(YearMonth.of(2026, 11));
        assertThat(v.parseMonth(" 2026-01 ")).isEqualTo(YearMonth.of(2026, 1));
        for (String bad : new String[] {null, "", "2026-1", "26-11", "2026/11", "nov", "2026-11-01", "2026-13", "2019-12"}) {
            assertThatThrownBy(() -> v.parseMonth(bad)).isInstanceOf(BadRequestException.class);
        }
    }

    @ParameterizedTest
    @ValueSource(strings = {"0", "0.00", "1", "99999.99", "100000000", "100000000.00", "10.5"})
    void totalsInRangeAreAcceptedWithScaleTwo(String raw) {
        assertThat(v.validateTotal(new BigDecimal(raw)).scale()).isEqualTo(2);
        assertThat(v.validateTotal(new BigDecimal(raw))).isEqualByComparingTo(raw);
    }

    @Test
    void totalsOutOfRangeOrWithTooManyDecimalsAreRejected() {
        assertThatThrownBy(() -> v.validateTotal(null)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.validateTotal(new BigDecimal("-0.01"))).hasMessage(PlanValidator.TOTAL_NEGATIVE_MESSAGE);
        assertThatThrownBy(() -> v.validateTotal(new BigDecimal("1.001"))).hasMessage(PlanValidator.TOTAL_DECIMALS_MESSAGE);
        assertThatThrownBy(() -> v.validateTotal(new BigDecimal("100000000.01"))).hasMessage(PlanValidator.TOTAL_MAX_MESSAGE);
        // trailing zeros beyond two decimals are harmless
        assertThat(v.validateTotal(new BigDecimal("5.5000"))).isEqualByComparingTo("5.5");
    }

    @Test
    void nameUsesNameRulesAndDefaultNameIsMonthYearBudget() {
        assertThat(v.normalizeName("  Diwali  ")).isEqualTo("Diwali");
        assertThatThrownBy(() -> v.normalizeName(" ")).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.normalizeName("x".repeat(101))).isInstanceOf(BadRequestException.class);
        assertThat(PlanValidator.defaultName(YearMonth.of(2026, 11))).isEqualTo("November 2026 budget");
        assertThat(PlanValidator.defaultName(YearMonth.of(2027, 1))).isEqualTo("January 2027 budget");
    }
}
