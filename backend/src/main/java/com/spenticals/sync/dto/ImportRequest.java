package com.spenticals.sync.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * Everything an offline profile holds, sent when it is upgraded to online. Ids are the phone's own; shared default
 * categories use the same ids on the phone and on the server.
 */
public record ImportRequest(
        @NotNull @Size(max = 2000) List<@NotNull @Valid CategoryItem> categories,
        @NotNull @Size(max = 2000) List<@NotNull @Valid SettingItem> categorySettings,
        @NotNull @Size(max = 600) List<@NotNull @Valid PlanItem> plans,
        @NotNull @Size(max = 50000) List<@NotNull @Valid TransactionItem> transactions,
        @Size(max = 500) List<@NotNull @Valid RecurringItem> recurring,
        @Size(max = 500) List<@NotNull @Valid LoanItem> loans,
        @Size(max = 500) List<@NotNull @Valid InvestmentItem> investments,
        @Size(max = 200) List<@NotNull @Valid RuleItem> rules
) {
    public record CategoryItem(@NotNull UUID id, UUID parentId, @NotNull String name, @NotNull String type,
            String icon, String color, int sortOrder, boolean archived) {
    }

    public record SettingItem(@NotNull UUID categoryId, String displayName, String icon, String color,
            boolean hidden) {
    }

    public record PlanItem(@NotNull UUID id, @NotNull String name, @NotNull LocalDate startDate, @NotNull BigDecimal totalAmount,
            boolean archived, @NotNull @Size(max = 200) List<@NotNull @Valid AllocationItem> allocations) {
    }

    public record AllocationItem(@NotNull UUID categoryId, @NotNull BigDecimal amount, Integer alertThresholdPct) {
    }

    public record RecurringItem(@NotNull UUID id, @NotNull UUID categoryId, @NotNull String type, @NotNull BigDecimal amount,
            String description, @NotNull String frequency, @NotNull LocalDate startDate, LocalDate endDate,
            LocalDate lastCreated) {
    }

    public record LoanItem(@NotNull UUID id, @NotNull @Valid com.spenticals.loans.dto.LoanRequest loan,
            @Size(max = 1000) List<@NotNull @Valid PaymentItem> payments) {
    }

    public record PaymentItem(@NotNull UUID id, @NotNull @Valid com.spenticals.loans.dto.PaymentRequest payment) {
    }

    public record InvestmentItem(@NotNull UUID id,
            @NotNull @Valid com.spenticals.investments.dto.InvestmentRequest investment) {
    }

    public record RuleItem(@NotNull UUID id, @NotNull @Valid com.spenticals.rules.dto.RuleRequest rule) {
    }

    public record TransactionItem(@NotNull UUID id, UUID categoryId, @NotNull String type, @NotNull BigDecimal amount,
            @NotNull LocalDate txnDate, String description, Instant createdAt) {
    }
}
