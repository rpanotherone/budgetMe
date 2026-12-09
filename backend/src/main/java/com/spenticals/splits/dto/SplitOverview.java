package com.spenticals.splits.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Everything the split screen shows. */
public record SplitOverview(List<Split> splits, List<Settlement> settlements, List<Balance> balances,
        List<Transfer> transfers) {

    public record Person(UUID userId, String name) {
    }

    public record Share(UUID userId, String name, BigDecimal amount) {
    }

    public record Split(UUID id, String description, BigDecimal amount, LocalDate date, String mode, Person paidBy,
            List<Share> shares, boolean canDelete) {
    }

    public record Settlement(UUID id, Person from, Person to, BigDecimal amount, LocalDate date, boolean canDelete) {
    }

    /** Positive: the others owe this person. {@code member} is false for someone who left the group. */
    public record Balance(UUID userId, String name, BigDecimal net, boolean member) {
    }

    /** A payment that would even things out. */
    public record Transfer(Person from, Person to, BigDecimal amount) {
    }
}
