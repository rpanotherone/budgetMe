package com.spenticals.splits.service;

import com.spenticals.common.exception.BadRequestException;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Money arithmetic of splits, in paise so nothing is lost to rounding. */
final class SplitMath {

    private SplitMath() {
    }

    static long paise(BigDecimal rupees) {
        if (rupees == null || rupees.stripTrailingZeros().scale() > 2) {
            throw new BadRequestException("Amounts can have at most 2 decimals");
        }
        return rupees.movePointRight(2).longValueExact();
    }

    static BigDecimal rupees(long paise) {
        return BigDecimal.valueOf(paise, 2);
    }

    /** Equal parts; the paise that do not divide go one each to the first people. */
    static long[] equal(long total, int people) {
        long[] out = new long[people];
        for (int i = 0; i < people; i++) {
            out[i] = total / people + (i < total % people ? 1 : 0);
        }
        return out;
    }

    static long[] exact(long total, List<BigDecimal> values) {
        long[] out = new long[values.size()];
        long sum = 0;
        for (int i = 0; i < out.length; i++) {
            out[i] = paise(values.get(i));
            if (out[i] < 0 || out[i] > total) {
                throw new BadRequestException("Each share must be between 0 and the total");
            }
            sum += out[i];
        }
        if (sum != total) {
            throw new BadRequestException("The shares must add up to the total");
        }
        return out;
    }

    static long[] percent(long total, List<BigDecimal> values) {
        long[] hundredths = new long[values.size()];
        long sum = 0;
        for (int i = 0; i < hundredths.length; i++) {
            hundredths[i] = paise(values.get(i)); // a percentage with 2 decimals, scaled the same way
            if (hundredths[i] < 0 || hundredths[i] > 10_000) {
                throw new BadRequestException("Each percentage must be between 0 and 100");
            }
            sum += hundredths[i];
        }
        if (sum != 10_000) {
            throw new BadRequestException("The percentages must add up to 100");
        }
        long[] out = new long[hundredths.length];
        long given = 0;
        for (int i = 0; i < out.length; i++) {
            out[i] = BigDecimal.valueOf(total).multiply(BigDecimal.valueOf(hundredths[i]))
                    .movePointLeft(4).longValue();
            given += out[i];
        }
        for (int i = 0; given < total; i = (i + 1) % out.length) {
            if (hundredths[i] > 0) {
                out[i]++;
                given++;
            }
        }
        return out;
    }

    record Owed(UUID from, UUID to, long paise) {
    }

    /** Few payments that bring every balance to zero: the biggest debtor pays the biggest creditor, repeatedly. */
    static List<Owed> transfers(Map<UUID, Long> balances) {
        List<UUID> ids = balances.keySet().stream().sorted().toList();
        Map<UUID, Long> left = new java.util.HashMap<>(balances);
        List<Owed> out = new ArrayList<>();
        while (true) {
            UUID debtor = null;
            UUID creditor = null;
            for (UUID id : ids) {
                long v = left.get(id);
                if (v < 0 && (debtor == null || v < left.get(debtor))) {
                    debtor = id;
                }
                if (v > 0 && (creditor == null || v > left.get(creditor))) {
                    creditor = id;
                }
            }
            if (debtor == null || creditor == null) {
                return out;
            }
            long amount = Math.min(-left.get(debtor), left.get(creditor));
            out.add(new Owed(debtor, creditor, amount));
            left.merge(debtor, amount, Long::sum);
            left.merge(creditor, -amount, Long::sum);
        }
    }
}
