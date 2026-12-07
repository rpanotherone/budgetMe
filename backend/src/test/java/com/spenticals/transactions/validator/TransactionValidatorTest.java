package com.spenticals.transactions.validator;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import java.math.BigDecimal;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class TransactionValidatorTest {

    private final TransactionValidator v = new TransactionValidator();
    private static final LocalDate TODAY = LocalDate.of(2026, 11, 30);

    @Test
    void parsesTheTypeInAnyCaseAndRejectsEverythingElse() {
        assertThat(v.parseType("expense")).isEqualTo(TransactionType.EXPENSE);
        assertThat(v.parseType(" INCOME ")).isEqualTo(TransactionType.INCOME);
        for (String bad : new String[] {null, "", "TRANSFER", "exp"}) {
            assertThatThrownBy(() -> v.parseType(bad)).isInstanceOf(BadRequestException.class)
                    .hasMessage("type must be EXPENSE or INCOME");
        }
        assertThat(v.parseTypeFilter(null)).isNull();
        assertThat(v.parseTypeFilter("  ")).isNull();
        assertThat(v.parseTypeFilter("income")).isEqualTo(TransactionType.INCOME);
        assertThatThrownBy(() -> v.parseTypeFilter("x")).isInstanceOf(BadRequestException.class);
    }

    @Test
    void amountMustBePositiveWithAtMostTwoDecimalsAndNotMoreThanTenCrore() {
        assertThat(v.validateAmount(new BigDecimal("0.01"))).isEqualByComparingTo("0.01").extracting(BigDecimal::scale).isEqualTo(2);
        assertThat(v.validateAmount(new BigDecimal("5"))).hasToString("5.00");
        assertThat(v.validateAmount(new BigDecimal("2.500"))).hasToString("2.50");
        assertThat(v.validateAmount(new BigDecimal("100000000"))).hasToString("100000000.00");
        for (String bad : new String[] {"0", "0.00", "-1", "-0.01"}) {
            assertThatThrownBy(() -> v.validateAmount(new BigDecimal(bad))).hasMessage("amount must be more than 0");
        }
        assertThatThrownBy(() -> v.validateAmount(null)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("1.001"))).hasMessage("amount can have at most 2 decimal places");
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("100000000.01"))).hasMessage("amount must not be more than 100000000.00");
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("1E+9"))).hasMessage("amount must not be more than 100000000.00");
        assertThatThrownBy(() -> v.validateAmount(new BigDecimal("1E-5"))).hasMessage("amount can have at most 2 decimal places");
    }

    @Test
    void dateIsBetween2000AndOneYearAfterToday() {
        assertThat(v.validateDate(LocalDate.of(2000, 1, 1), TODAY)).isEqualTo(LocalDate.of(2000, 1, 1));
        assertThat(v.validateDate(TODAY, TODAY)).isEqualTo(TODAY);
        assertThat(v.validateDate(TODAY.plusYears(1), TODAY)).isEqualTo(TODAY.plusYears(1));
        assertThatThrownBy(() -> v.validateDate(LocalDate.of(1999, 12, 31), TODAY)).hasMessage("txnDate must not be before 2000-01-01");
        assertThatThrownBy(() -> v.validateDate(TODAY.plusYears(1).plusDays(1), TODAY)).hasMessage("txnDate must not be more than 1 year in the future");
        assertThat(v.validateDate(null, TODAY)).isEqualTo(TODAY); // missing date defaults to today
        // leap day: one year after 2028-02-29 is 2029-02-28
        assertThat(v.validateDate(LocalDate.of(2029, 2, 28), LocalDate.of(2028, 2, 29))).isNotNull();
        assertThatThrownBy(() -> v.validateDate(LocalDate.of(2029, 3, 1), LocalDate.of(2028, 2, 29))).isInstanceOf(BadRequestException.class);
    }

    @Test
    void descriptionIsTrimmedNormalisedAndLimited() {
        assertThat(v.normalizeDescription(null)).isNull();
        assertThat(v.normalizeDescription("   ")).isNull();
        assertThat(v.normalizeDescription("")).isNull();
        assertThat(v.normalizeDescription("  milk  ")).isEqualTo("milk");
        assertThat(v.normalizeDescription("café")).isEqualTo("café"); // NFC
        assertThat(v.normalizeDescription("a".repeat(500))).hasSize(500);
        assertThat(v.normalizeDescription("😀".repeat(500))).isNotNull(); // 500 code points, 1000 chars
        assertThatThrownBy(() -> v.normalizeDescription("a".repeat(501))).hasMessage("description must be at most 500 characters");
        assertThatThrownBy(() -> v.normalizeDescription("😀".repeat(501))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.normalizeDescription("a\nb")).hasMessage("description must not contain control characters");
        assertThatThrownBy(() -> v.normalizeDescription("a\u0000b")).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.normalizeDescription("a\tb")).isInstanceOf(BadRequestException.class);
    }

    @Test
    void searchPatternEscapesWildcardsAndLowercases() {
        assertThat(v.likePattern(null)).isNull();
        assertThat(v.likePattern("   ")).isNull();
        assertThat(v.likePattern("Milk")).isEqualTo("%milk%");
        assertThat(v.likePattern("50%")).isEqualTo("%50!%%");
        assertThat(v.likePattern("a_b")).isEqualTo("%a!_b%");
        assertThat(v.likePattern("!")).isEqualTo("%!!%");
        assertThat(v.likePattern("%_!")).isEqualTo("%!%!_!!%");
        assertThat(v.likePattern("\\")).isEqualTo("%\\%"); // backslash is not special for escape '!'
        assertThat(v.likePattern("x".repeat(100))).hasSize(102);
        assertThatThrownBy(() -> v.likePattern("x".repeat(101))).hasMessageContaining("q must be at most 100");
        assertThatThrownBy(() -> v.likePattern("a\nb")).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.likePattern("a\u0000")).isInstanceOf(BadRequestException.class);
    }

    @Test
    void rangesAndPaging() {
        v.validateDateRange(null, null);
        v.validateDateRange(TODAY, null);
        v.validateDateRange(TODAY, TODAY);
        assertThatThrownBy(() -> v.validateDateRange(TODAY.plusDays(1), TODAY)).hasMessage("from must not be after to");
        v.validateAmountRange(null, null);
        v.validateAmountRange(BigDecimal.ZERO, BigDecimal.TEN);
        v.validateAmountRange(BigDecimal.TEN, BigDecimal.TEN);
        assertThatThrownBy(() -> v.validateAmountRange(BigDecimal.TEN, BigDecimal.ONE)).hasMessage("minAmount must not be more than maxAmount");
        assertThatThrownBy(() -> v.validateAmountRange(new BigDecimal("-1"), null)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.validateAmountRange(null, new BigDecimal("-1"))).isInstanceOf(BadRequestException.class);

        assertThat(v.validatePage(null)).isZero();
        assertThat(v.validatePage(7)).isEqualTo(7);
        assertThat(v.validatePage(100_000)).isEqualTo(100_000);
        assertThatThrownBy(() -> v.validatePage(-1)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.validatePage(100_001)).isInstanceOf(BadRequestException.class);
        assertThat(v.validateSize(null)).isEqualTo(20);
        assertThat(v.validateSize(1)).isEqualTo(1);
        assertThat(v.validateSize(100)).isEqualTo(100);
        assertThatThrownBy(() -> v.validateSize(0)).hasMessage("size must be between 1 and 100");
        assertThatThrownBy(() -> v.validateSize(101)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> v.validateSize(-5)).isInstanceOf(BadRequestException.class);
    }
}
