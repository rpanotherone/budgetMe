package com.spenticals.transactions.validator;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import java.math.BigDecimal;
import java.text.Normalizer;
import java.time.LocalDate;
import java.util.Locale;
import org.springframework.stereotype.Component;

/** Input rules of the transactions module that are not plain bean-validation annotations. */
@Component
public class TransactionValidator {

    public static final BigDecimal MAX_AMOUNT = new BigDecimal("100000000.00"); // 10 crore
    public static final LocalDate MIN_DATE = LocalDate.of(2000, 1, 1);
    public static final int MAX_DESCRIPTION = 500;
    public static final int MAX_SEARCH = 100;
    public static final int DEFAULT_PAGE_SIZE = 20;
    public static final int MAX_PAGE_SIZE = 100;
    public static final int MAX_PAGE = 100_000;

    public static final String TYPE_MESSAGE = "type must be EXPENSE or INCOME";
    public static final String AMOUNT_MESSAGE = "amount must be more than 0";
    public static final String AMOUNT_DECIMALS_MESSAGE = "amount can have at most 2 decimal places";
    public static final String AMOUNT_MAX_MESSAGE = "amount must not be more than " + MAX_AMOUNT.toPlainString();
    public static final String DATE_MIN_MESSAGE = "txnDate must not be before " + MIN_DATE;
    public static final String DATE_MAX_MESSAGE = "txnDate must not be more than 1 year in the future";
    public static final String DESCRIPTION_MESSAGE = "description must be at most " + MAX_DESCRIPTION + " characters";
    public static final String SEARCH_MESSAGE =
            "q must be at most " + MAX_SEARCH + " characters and have no control characters";
    public static final String RANGE_MESSAGE = "from must not be after to";
    public static final String AMOUNT_RANGE_MESSAGE = "minAmount must not be more than maxAmount";
    public static final String FILTER_AMOUNT_MESSAGE = "minAmount and maxAmount must not be negative";
    public static final String PAGE_MESSAGE = "page must be between 0 and " + MAX_PAGE;
    public static final String SIZE_MESSAGE = "size must be between 1 and " + MAX_PAGE_SIZE;

    /** EXPENSE or INCOME (any case), else 400. */
    public TransactionType parseType(String raw) {
        if (raw == null) {
            throw new BadRequestException(TYPE_MESSAGE);
        }
        try {
            return TransactionType.valueOf(raw.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException unknown) {
            throw new BadRequestException(TYPE_MESSAGE);
        }
    }

    /** Null or blank means "no filter". */
    public TransactionType parseTypeFilter(String raw) {
        return raw == null || raw.isBlank() ? null : parseType(raw);
    }

    /** More than 0, at most 2 decimals, at most 10 crore; returned with scale 2. */
    public BigDecimal validateAmount(BigDecimal raw) {
        if (raw == null || raw.signum() <= 0) {
            throw new BadRequestException(AMOUNT_MESSAGE);
        }
        if (raw.stripTrailingZeros().scale() > 2) {
            throw new BadRequestException(AMOUNT_DECIMALS_MESSAGE);
        }
        BigDecimal scaled = raw.setScale(2);
        if (scaled.compareTo(MAX_AMOUNT) > 0) {
            throw new BadRequestException(AMOUNT_MAX_MESSAGE);
        }
        return scaled;
    }

    /** From 2000-01-01 up to one year after {@code today}; a missing date defaults to {@code today} (create only). */
    public LocalDate validateDate(LocalDate raw, LocalDate today) {
        LocalDate date = raw == null ? today : raw;
        if (date.isBefore(MIN_DATE)) {
            throw new BadRequestException(DATE_MIN_MESSAGE);
        }
        if (date.isAfter(today.plusYears(1))) {
            throw new BadRequestException(DATE_MAX_MESSAGE);
        }
        return date;
    }

    /** NFC, trimmed, at most 500 code points, no control characters; blank means "no description" (null). */
    public String normalizeDescription(String raw) {
        if (raw == null) {
            return null;
        }
        String text = Normalizer.normalize(raw, Normalizer.Form.NFC).strip();
        if (text.isEmpty()) {
            return null;
        }
        if (text.codePoints().anyMatch(Character::isISOControl)) {
            throw new BadRequestException("description must not contain control characters");
        }
        if (text.codePointCount(0, text.length()) > MAX_DESCRIPTION) {
            throw new BadRequestException(DESCRIPTION_MESSAGE);
        }
        return text;
    }

    /** The {@code q} filter as a LIKE pattern for escape character '!': wildcards typed by the user are literals. */
    public String likePattern(String raw) {
        if (raw == null) {
            return null;
        }
        String q = Normalizer.normalize(raw, Normalizer.Form.NFC).strip();
        if (q.isEmpty()) {
            return null;
        }
        if (q.codePointCount(0, q.length()) > MAX_SEARCH || q.codePoints().anyMatch(Character::isISOControl)) {
            throw new BadRequestException(SEARCH_MESSAGE);
        }
        String escaped = q.toLowerCase(Locale.ROOT).replace("!", "!!").replace("%", "!%").replace("_", "!_");
        return "%" + escaped + "%";
    }

    public void validateDateRange(LocalDate from, LocalDate to) {
        if (from != null && to != null && from.isAfter(to)) {
            throw new BadRequestException(RANGE_MESSAGE);
        }
    }

    public void validateAmountRange(BigDecimal min, BigDecimal max) {
        if ((min != null && min.signum() < 0) || (max != null && max.signum() < 0)) {
            throw new BadRequestException(FILTER_AMOUNT_MESSAGE);
        }
        if (min != null && max != null && min.compareTo(max) > 0) {
            throw new BadRequestException(AMOUNT_RANGE_MESSAGE);
        }
    }

    public int validatePage(Integer page) {
        int p = page == null ? 0 : page;
        if (p < 0 || p > MAX_PAGE) {
            throw new BadRequestException(PAGE_MESSAGE);
        }
        return p;
    }

    public int validateSize(Integer size) {
        int s = size == null ? DEFAULT_PAGE_SIZE : size;
        if (s < 1 || s > MAX_PAGE_SIZE) {
            throw new BadRequestException(SIZE_MESSAGE);
        }
        return s;
    }
}
