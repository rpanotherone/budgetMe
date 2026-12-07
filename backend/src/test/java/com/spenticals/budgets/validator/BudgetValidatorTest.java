package com.spenticals.budgets.validator;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.exception.BadRequestException;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class BudgetValidatorTest {

    private final BudgetValidator v = new BudgetValidator();

    @Test
    void amountMustBePositiveWithAtMostTwoDecimalsAndAtMostOneCrore() {
        assertThat(v.validateAmount(new BigDecimal("0.01"))).isEqualByComparingTo("0.01");
        assertThat(v.validateAmount(new BigDecimal("10000000"))).isEqualByComparingTo("10000000.00");
        assertThat(v.validateAmount(new BigDecimal("250.5")).scale()).isEqualTo(2);
        assertThat(v.validateAmount(new BigDecimal("1.1000"))).isEqualByComparingTo("1.10");
        assertThatThrownBy(() -> v.validateAmount(null)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.validateAmount(BigDecimal.ZERO)).hasMessage(BudgetValidator.AMOUNT_POSITIVE_MESSAGE);
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("-1"))).hasMessage(BudgetValidator.AMOUNT_POSITIVE_MESSAGE);
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("0.001"))).hasMessage(BudgetValidator.AMOUNT_DECIMALS_MESSAGE);
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("10000000.01"))).hasMessage(BudgetValidator.AMOUNT_MAX_MESSAGE);
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("1E+9"))).hasMessage(BudgetValidator.AMOUNT_MAX_MESSAGE);
    }

    @Test
    void thresholdIsNullOr75Or80Or90() {
        assertThat(v.validateThreshold(null)).isNull();
        assertThat(v.validateThreshold(75)).isEqualTo(75);
        assertThat(v.validateThreshold(80)).isEqualTo(80);
        assertThat(v.validateThreshold(90)).isEqualTo(90);
        for (int bad : new int[] {0, 74, 76, 79, 81, 85, 89, 91, 100, -80}) {
            assertThatThrownBy(() -> v.validateThreshold(bad)).hasMessage(BudgetValidator.THRESHOLD_MESSAGE);
        }
    }

    @Test
    void storedNullMeansTheDefault80() {
        assertThat(BudgetValidator.effectiveThreshold(null)).isEqualTo(80);
        assertThat(BudgetValidator.effectiveThreshold(75)).isEqualTo(75);
        assertThat(BudgetValidator.effectiveThreshold(90)).isEqualTo(90);
    }
}
