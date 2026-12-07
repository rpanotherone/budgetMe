package com.spenticals.plans.service;

import com.spenticals.budgets.entity.BudgetAllocation;
import com.spenticals.budgets.repository.BudgetAllocationRepository;
import com.spenticals.budgets.service.AllocationService;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.PeriodType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.dto.CreatePlanRequest;
import com.spenticals.plans.dto.PlanResponse;
import com.spenticals.plans.dto.UpdatePlanRequest;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.mapper.PlanMapper;
import com.spenticals.plans.repository.PlanAllocationTotals;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.YearMonth;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PlanServiceImpl implements PlanService {

    public static final String NOT_FOUND_MESSAGE = "Plan not found";
    public static final String MONTH_TAKEN_MESSAGE = "This group already has a plan for this month. Archive it first";
    public static final String NO_PREVIOUS_MESSAGE = "There is no plan for the previous month to copy from";
    public static final String ARCHIVED_EDIT_MESSAGE = "This plan is archived. Restore it before editing it";
    public static final String NOTHING_TO_UPDATE_MESSAGE = "Provide a field to update";
    public static final String HAS_TRANSACTIONS_MESSAGE =
            "This plan has transactions and cannot be deleted. Archive it instead";
    public static final String IN_USE_MESSAGE =
            "This plan is used by other records and cannot be deleted. Archive it instead";

    private static final Logger log = LoggerFactory.getLogger(PlanServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final PlanRepository planRepository;
    private final BudgetAllocationRepository allocationRepository;
    private final AllocationService allocationService;
    private final PlanValidator validator;
    private final PlanMapper mapper;

    public PlanServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            PlanRepository planRepository, BudgetAllocationRepository allocationRepository,
            AllocationService allocationService, PlanValidator validator, PlanMapper mapper) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.planRepository = planRepository;
        this.allocationRepository = allocationRepository;
        this.allocationService = allocationService;
        this.validator = validator;
        this.mapper = mapper;
    }

    private GroupAccess writeAccess(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }

    private Plan load(UUID groupId, UUID planId) {
        return planRepository.findInGroup(groupId, planId)
                .orElseThrow(() -> new ResourceNotFoundException(NOT_FOUND_MESSAGE));
    }

    private PlanResponse respond(Plan plan) {
        return respond(plan, null, null);
    }

    private PlanResponse respond(Plan plan, Integer copied, Integer skipped) {
        List<BudgetAllocation> all = allocationRepository.findAllOfPlan(plan.getId());
        BigDecimal sum = all.stream().map(BudgetAllocation::getAllocatedAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        return mapper.toResponse(plan, all.size(), sum.setScale(2), copied, skipped);
    }

    // ---- read -----------------------------------------------------------------------------------------------------

    @Override
    @Transactional(readOnly = true)
    public List<PlanResponse> list(Principal principal, UUID groupId, String month, boolean includeArchived) {
        LocalDate from = LocalDate.of(1900, 1, 1);
        LocalDate to = LocalDate.of(9999, 12, 31);
        if (month != null && !month.isBlank()) {
            YearMonth ym = validator.parseMonth(month);
            from = ym.atDay(1);
            to = ym.atDay(1);
        }
        accessService.requireMember(groupId, principal);
        Map<UUID, PlanAllocationTotals> totals = new HashMap<>();
        for (PlanAllocationTotals t : planRepository.allocationTotals(groupId)) {
            totals.put(t.planId(), t);
        }
        return planRepository.list(groupId, from, to, includeArchived).stream().map(p -> {
            PlanAllocationTotals t = totals.get(p.getId());
            return mapper.toResponse(p, t == null ? 0 : t.count(), t == null ? null : t.total().setScale(2));
        }).toList();
    }

    @Override
    @Transactional(readOnly = true)
    public PlanResponse get(Principal principal, UUID groupId, UUID planId) {
        accessService.requireMember(groupId, principal);
        return respond(load(groupId, planId));
    }

    // ---- create ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public PlanResponse create(Principal principal, UUID groupId, CreatePlanRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        PeriodType periodType = validator.validatePeriodType(request.periodType());
        String currency = validator.validateCurrency(request.currency());
        YearMonth ym = validator.validateMonth(request.year(), request.month());
        String name = request.name() == null || request.name().isBlank() ? PlanValidator.defaultName(ym)
                : validator.normalizeName(request.name());
        boolean copy = Boolean.TRUE.equals(request.copyFromPrevious());
        BigDecimal total = request.totalAmount() == null ? null : validator.validateTotal(request.totalAmount());

        LocalDate start = ym.atDay(1);
        if (planRepository.findActiveByMonth(groupId, start).isPresent()) {
            throw new ConflictException(MONTH_TAKEN_MESSAGE);
        }
        Plan previous = null;
        if (copy) {
            previous = planRepository.findActiveByMonth(groupId, ym.minusMonths(1).atDay(1))
                    .orElseThrow(() -> new ResourceNotFoundException(NO_PREVIOUS_MESSAGE));
            if (total == null) {
                total = previous.getTotalAmount();
            }
        }

        Plan plan = new Plan();
        plan.setGroup(access.group());
        plan.setName(name);
        plan.setCurrency(currency);
        plan.setPeriodType(periodType);
        plan.setStartDate(start);
        plan.setEndDate(ym.atEndOfMonth());
        plan.setTotalAmount(total == null ? BigDecimal.ZERO.setScale(2) : total);
        Plan saved;
        try {
            saved = planRepository.saveAndFlush(plan);
        } catch (DataIntegrityViolationException e) {
            throw new ConflictException(MONTH_TAKEN_MESSAGE);
        }
        Integer copied = null;
        Integer skipped = null;
        if (previous != null) {
            AllocationService.CopyResult result = allocationService.copyAllocations(access, previous, saved);
            copied = result.copied();
            skipped = result.skipped();
        }
        log.info("plan.created groupId={} planId={} period={} copied={} actorId={}", groupId, saved.getId(), ym,
                copied, access.user().getId());
        return respond(saved, copied, skipped);
    }

    // ---- update ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public PlanResponse update(Principal principal, UUID groupId, UUID planId, UpdatePlanRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = load(groupId, planId);
        if (request.name() == null && request.totalAmount() == null) {
            throw new BadRequestException(NOTHING_TO_UPDATE_MESSAGE);
        }
        String name = request.name() == null ? null : validator.normalizeName(request.name());
        BigDecimal total = request.totalAmount() == null ? null : validator.validateTotal(request.totalAmount());
        if (plan.isArchived()) {
            throw new ConflictException(ARCHIVED_EDIT_MESSAGE);
        }
        if (total != null) {
            BigDecimal allocated = planRepository.sumAllocations(planId);
            if (total.compareTo(allocated) < 0) {
                throw new ConflictException("The plan total (INR " + total.toPlainString()
                        + ") cannot be less than what is already allocated (INR " + allocated.setScale(2).toPlainString()
                        + "). Lower the allocations first");
            }
            plan.setTotalAmount(total);
        }
        if (name != null) {
            plan.setName(name);
        }
        planRepository.saveAndFlush(plan);
        log.info("plan.updated groupId={} planId={} actorId={}", groupId, planId, access.user().getId());
        return respond(plan);
    }

    // ---- archive / restore / delete -------------------------------------------------------------------------------

    @Override
    @Transactional
    public PlanResponse archive(Principal principal, UUID groupId, UUID planId) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = load(groupId, planId);
        if (!plan.isArchived()) {
            plan.setArchivedAt(OffsetDateTime.now());
            planRepository.saveAndFlush(plan);
            log.info("plan.archived groupId={} planId={} actorId={}", groupId, planId, access.user().getId());
        }
        return respond(plan);
    }

    @Override
    @Transactional
    public PlanResponse restore(Principal principal, UUID groupId, UUID planId) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = load(groupId, planId);
        if (plan.isArchived()) {
            if (planRepository.findActiveByMonth(groupId, plan.getStartDate()).isPresent()) {
                throw new ConflictException(MONTH_TAKEN_MESSAGE);
            }
            plan.setArchivedAt(null);
            try {
                planRepository.saveAndFlush(plan);
            } catch (DataIntegrityViolationException e) {
                throw new ConflictException(MONTH_TAKEN_MESSAGE);
            }
            log.info("plan.restored groupId={} planId={} actorId={}", groupId, planId, access.user().getId());
        }
        return respond(plan);
    }

    @Override
    @Transactional
    public void delete(Principal principal, UUID groupId, UUID planId) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = load(groupId, planId);
        if (planRepository.hasTransactions(planId)) {
            throw new ConflictException(HAS_TRANSACTIONS_MESSAGE);
        }
        try {
            allocationRepository.deleteAllOfPlan(planId);
            planRepository.delete(plan);
            planRepository.flush();
        } catch (DataIntegrityViolationException e) {
            throw new ConflictException(IN_USE_MESSAGE);
        }
        log.info("plan.deleted groupId={} planId={} actorId={}", groupId, planId, access.user().getId());
    }
}
