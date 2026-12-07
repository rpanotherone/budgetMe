package com.spenticals.plans.mapper;

import com.spenticals.plans.dto.PlanResponse;
import com.spenticals.plans.entity.Plan;
import java.math.BigDecimal;
import org.springframework.stereotype.Component;

@Component
public class PlanMapper {

    public PlanResponse toResponse(Plan p, long allocationCount, BigDecimal allocated) {
        return toResponse(p, allocationCount, allocated, null, null);
    }

    public PlanResponse toResponse(Plan p, long allocationCount, BigDecimal allocated, Integer copied, Integer skipped) {
        BigDecimal alloc = allocated == null ? BigDecimal.ZERO.setScale(2) : allocated;
        return new PlanResponse(p.getId(), p.getGroup().getId(), p.getName(), p.getCurrency(), p.getPeriodType().name(),
                String.format("%04d-%02d", p.getStartDate().getYear(), p.getStartDate().getMonthValue()),
                p.getStartDate().getYear(), p.getStartDate().getMonthValue(), p.getStartDate(), p.getEndDate(),
                p.getTotalAmount(), alloc, p.getTotalAmount().subtract(alloc), (int) allocationCount, p.isArchived(),
                copied, skipped);
    }
}
