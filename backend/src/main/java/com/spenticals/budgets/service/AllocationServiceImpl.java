package com.spenticals.budgets.service;

import com.spenticals.budgets.dto.AllocationListResponse;
import com.spenticals.budgets.dto.AllocationRequest;
import com.spenticals.budgets.dto.AllocationResponse;
import com.spenticals.budgets.dto.BulkAllocationsRequest;
import com.spenticals.budgets.dto.PatchThresholdRequest;
import com.spenticals.budgets.dto.PutAllocationRequest;
import com.spenticals.budgets.entity.BudgetAllocation;
import com.spenticals.budgets.mapper.AllocationMapper;
import com.spenticals.budgets.repository.BudgetAllocationRepository;
import com.spenticals.budgets.validator.BudgetValidator;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.mapper.CategoryMapper;
import com.spenticals.categories.repository.CategoryGroupSettingRepository;
import com.spenticals.categories.repository.CategoryRepository;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AllocationServiceImpl implements AllocationService {

    public static final String PLAN_NOT_FOUND_MESSAGE = "Plan not found";
    public static final String CATEGORY_NOT_FOUND_MESSAGE = "Category not found";
    public static final String ALLOCATION_NOT_FOUND_MESSAGE = "Allocation not found";
    public static final String ARCHIVED_PLAN_MESSAGE = "This plan is archived. Restore it before changing it";
    public static final String EXPENSE_ONLY_MESSAGE = "Only expense categories can be budgeted";
    public static final String DUPLICATE_MESSAGE = "Each category can appear only once in a plan";
    public static final String CATEGORY_ARCHIVED_MESSAGE = "This category is archived and cannot get a new allocation";
    public static final String CATEGORY_HIDDEN_MESSAGE = "This category is hidden and cannot get a new allocation";

    private static final Logger log = LoggerFactory.getLogger(AllocationServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final PlanRepository planRepository;
    private final BudgetAllocationRepository allocationRepository;
    private final CategoryRepository categoryRepository;
    private final CategoryGroupSettingRepository settingRepository;
    private final BudgetValidator validator;
    private final PlanValidator planValidator;
    private final AllocationMapper mapper;

    public AllocationServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            PlanRepository planRepository, BudgetAllocationRepository allocationRepository,
            CategoryRepository categoryRepository, CategoryGroupSettingRepository settingRepository,
            BudgetValidator validator, PlanValidator planValidator, AllocationMapper mapper) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.planRepository = planRepository;
        this.allocationRepository = allocationRepository;
        this.categoryRepository = categoryRepository;
        this.settingRepository = settingRepository;
        this.validator = validator;
        this.planValidator = planValidator;
        this.mapper = mapper;
    }

    /** Amount and threshold requested for one category. */
    private record Desired(BigDecimal amount, Integer threshold) {
    }

    /** The categories one group can see plus its overrides. */
    private record Scope(Map<UUID, Category> byId, Map<UUID, CategoryGroupSetting> settings) {
    }

    private Scope loadScope(UUID groupId) {
        Map<UUID, Category> byId = new HashMap<>();
        for (Category c : categoryRepository.findAllInScope(groupId)) {
            byId.put(c.getId(), c);
        }
        Map<UUID, CategoryGroupSetting> settings = new HashMap<>();
        for (CategoryGroupSetting s : settingRepository.findAllOfGroup(groupId)) {
            settings.put(s.getCategory().getId(), s);
        }
        return new Scope(byId, settings);
    }

    private Map<UUID, CategoryGroupSetting> loadSettings(UUID groupId) {
        Map<UUID, CategoryGroupSetting> settings = new HashMap<>();
        for (CategoryGroupSetting s : settingRepository.findAllOfGroup(groupId)) {
            settings.put(s.getCategory().getId(), s);
        }
        return settings;
    }

    /** ADMIN/EDITOR; locks the group row so every write of one group is serialised (totals cannot be raced). */
    private GroupAccess writeAccess(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }

    private Plan loadPlan(UUID groupId, UUID planId) {
        return planRepository.findInGroup(groupId, planId)
                .orElseThrow(() -> new ResourceNotFoundException(PLAN_NOT_FOUND_MESSAGE));
    }

    private Plan loadWritablePlan(UUID groupId, UUID planId) {
        Plan plan = loadPlan(groupId, planId);
        if (plan.isArchived()) {
            throw new ConflictException(ARCHIVED_PLAN_MESSAGE);
        }
        return plan;
    }

    // ---- read -----------------------------------------------------------------------------------------------------

    @Override
    @Transactional(readOnly = true)
    public AllocationListResponse list(Principal principal, UUID groupId, UUID planId) {
        accessService.requireMember(groupId, principal);
        Plan plan = loadPlan(groupId, planId);
        return mapper.toList(plan, allocationRepository.findAllOfPlan(planId), loadSettings(groupId));
    }

    // ---- writes ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public AllocationWrite put(Principal principal, UUID groupId, UUID planId, UUID categoryId,
            PutAllocationRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = loadWritablePlan(groupId, planId);
        Desired desired = new Desired(validator.validateAmount(request.amount()),
                validator.validateThreshold(request.alertThresholdPct()));
        boolean existed = allocationRepository.findAllOfPlan(planId).stream()
                .anyMatch(a -> a.getCategory().getId().equals(categoryId));
        Map<UUID, Desired> wanted = new LinkedHashMap<>();
        wanted.put(categoryId, desired);
        Scope scope = loadScope(groupId);
        List<BudgetAllocation> result = apply(plan, scope, wanted, false, null);
        BudgetAllocation saved = result.stream().filter(a -> a.getCategory().getId().equals(categoryId)).findFirst()
                .orElseThrow();
        log.info("allocation.put groupId={} planId={} categoryId={} created={} actorId={}", groupId, planId,
                categoryId, !existed, access.user().getId());
        return new AllocationWrite(mapper.toResponse(saved, scope.settings()), !existed);
    }

    @Override
    @Transactional
    public AllocationResponse patchThreshold(Principal principal, UUID groupId, UUID planId, UUID categoryId,
            PatchThresholdRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = loadWritablePlan(groupId, planId);
        Integer threshold = validator.validateThreshold(request.alertThresholdPct());
        BudgetAllocation a = allocationRepository.findAllOfPlan(planId).stream()
                .filter(x -> x.getCategory().getId().equals(categoryId)).findFirst()
                .orElseThrow(() -> new ResourceNotFoundException(ALLOCATION_NOT_FOUND_MESSAGE));
        a.setAlertThresholdPct(threshold);
        allocationRepository.saveAndFlush(a);
        log.info("allocation.threshold groupId={} planId={} categoryId={} pct={} actorId={}", groupId, plan.getId(),
                categoryId, threshold, access.user().getId());
        return mapper.toResponse(a, loadSettings(groupId));
    }

    @Override
    @Transactional
    public void delete(Principal principal, UUID groupId, UUID planId, UUID categoryId) {
        GroupAccess access = writeAccess(principal, groupId);
        loadWritablePlan(groupId, planId);
        BudgetAllocation a = allocationRepository.findAllOfPlan(planId).stream()
                .filter(x -> x.getCategory().getId().equals(categoryId)).findFirst()
                .orElseThrow(() -> new ResourceNotFoundException(ALLOCATION_NOT_FOUND_MESSAGE));
        allocationRepository.delete(a);
        allocationRepository.flush();
        log.info("allocation.deleted groupId={} planId={} categoryId={} actorId={}", groupId, planId, categoryId,
                access.user().getId());
    }

    @Override
    @Transactional
    public AllocationListResponse replaceAll(Principal principal, UUID groupId, UUID planId,
            BulkAllocationsRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        Plan plan = loadWritablePlan(groupId, planId);
        Map<UUID, Desired> wanted = new LinkedHashMap<>();
        for (AllocationRequest r : request.allocations()) {
            Desired d = new Desired(validator.validateAmount(r.amount()), validator.validateThreshold(r.alertThresholdPct()));
            if (wanted.put(r.categoryId(), d) != null) {
                throw new BadRequestException(DUPLICATE_MESSAGE);
            }
        }
        BigDecimal newTotal = request.totalAmount() == null ? null : planValidator.validateTotal(request.totalAmount());
        Scope scope = loadScope(groupId);
        List<BudgetAllocation> result = apply(plan, scope, wanted, true, newTotal);
        log.info("allocation.replaced groupId={} planId={} count={} actorId={}", groupId, planId, result.size(),
                access.user().getId());
        return mapper.toList(plan, result, scope.settings());
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public CopyResult copyAllocations(GroupAccess access, Plan from, Plan to) {
        UUID groupId = access.groupId();
        Scope scope = loadScope(groupId);
        Map<UUID, Desired> wanted = new LinkedHashMap<>();
        int skipped = 0;
        for (BudgetAllocation a : allocationRepository.findAllOfPlan(from.getId())) {
            Category c = scope.byId().get(a.getCategory().getId());
            if (c == null || c.isArchived() || AllocationMapper.isHidden(c, scope.settings())
                    || c.getType() != TransactionType.EXPENSE) {
                skipped++;
                continue;
            }
            wanted.put(c.getId(), new Desired(a.getAllocatedAmount(), a.getAlertThresholdPct()));
        }
        if (!wanted.isEmpty()) {
            apply(to, scope, wanted, false, null);
        }
        return new CopyResult(wanted.size(), skipped);
    }

    // ---- the one place that validates and writes ------------------------------------------------------------------


    /**
     * Validates the resulting set of the plan and writes it. {@code replaceAll} drops every allocation that is not in
     * {@code wanted}; otherwise {@code wanted} is merged into the existing allocations. All-or-nothing: any failure
     * throws before or rolls back the surrounding transaction.
     *
     * <p>Rules (all checked on the FINAL set): the category is in scope of the group (404), is an EXPENSE category
     * (400), is neither archived nor hidden unless it already has an allocation in this plan (409); no parent and
     * child of the same tree both allocated (409); the sum does not exceed the total (409).
     */
    private List<BudgetAllocation> apply(Plan plan, Scope scope, Map<UUID, Desired> wanted, boolean replaceAll,
            BigDecimal newTotal) {
        Map<UUID, BudgetAllocation> existing = new LinkedHashMap<>();
        for (BudgetAllocation a : allocationRepository.findAllOfPlan(plan.getId())) {
            existing.put(a.getCategory().getId(), a);
        }

        for (Map.Entry<UUID, Desired> e : wanted.entrySet()) {
            Category c = scope.byId().get(e.getKey());
            if (c == null) {
                throw new ResourceNotFoundException(CATEGORY_NOT_FOUND_MESSAGE);
            }
            if (c.getType() != TransactionType.EXPENSE) {
                throw new BadRequestException(EXPENSE_ONLY_MESSAGE);
            }
            if (!existing.containsKey(c.getId())) {
                if (c.isArchived()) {
                    throw new ConflictException(CATEGORY_ARCHIVED_MESSAGE);
                }
                if (AllocationMapper.isHidden(c, scope.settings())) {
                    throw new ConflictException(CATEGORY_HIDDEN_MESSAGE);
                }
            }
        }

        // Final set: category id -> amount (and the category for the tree check).
        Map<UUID, BigDecimal> finalAmounts = new LinkedHashMap<>();
        Map<UUID, Category> finalCategories = new LinkedHashMap<>();
        if (!replaceAll) {
            for (BudgetAllocation a : existing.values()) {
                finalAmounts.put(a.getCategory().getId(), a.getAllocatedAmount());
                finalCategories.put(a.getCategory().getId(), a.getCategory());
            }
        }
        for (Map.Entry<UUID, Desired> e : wanted.entrySet()) {
            finalAmounts.put(e.getKey(), e.getValue().amount());
            finalCategories.put(e.getKey(), scope.byId().get(e.getKey()));
        }
        for (Category c : finalCategories.values()) {
            if (c.getParent() != null && finalCategories.containsKey(c.getParent().getId())) {
                Category parent = finalCategories.get(c.getParent().getId());
                throw new ConflictException("'" + CategoryMapper.effectiveName(parent, scope.settings().get(parent.getId()))
                        + "' and its sub-category '" + CategoryMapper.effectiveName(c, scope.settings().get(c.getId()))
                        + "' cannot both have an allocation in the same plan. Keep only one of them");
            }
        }
        BigDecimal total = newTotal != null ? newTotal : plan.getTotalAmount();
        BigDecimal sum = finalAmounts.values().stream().reduce(BigDecimal.ZERO, BigDecimal::add);
        if (sum.compareTo(total) > 0) {
            throw new ConflictException("The allocations (INR " + sum.setScale(2).toPlainString()
                    + ") would be more than the plan total (INR " + total.setScale(2).toPlainString()
                    + "). Raise the total or lower an allocation");
        }

        try {
            if (newTotal != null && newTotal.compareTo(plan.getTotalAmount()) != 0) {
                plan.setTotalAmount(newTotal);
                planRepository.saveAndFlush(plan);
            }
            if (replaceAll) {
                for (Map.Entry<UUID, BudgetAllocation> e : existing.entrySet()) {
                    if (!wanted.containsKey(e.getKey())) {
                        allocationRepository.delete(e.getValue());
                    }
                }
                allocationRepository.flush();
            }
            for (Map.Entry<UUID, Desired> e : wanted.entrySet()) {
                BudgetAllocation a = existing.get(e.getKey());
                if (a == null) {
                    a = new BudgetAllocation();
                    a.setPlan(plan);
                    a.setCategory(scope.byId().get(e.getKey()));
                    a.setPeriodStart(plan.getStartDate());
                    a.setPeriodEnd(plan.getEndDate());
                }
                a.setAllocatedAmount(e.getValue().amount());
                a.setAlertThresholdPct(e.getValue().threshold());
                allocationRepository.saveAndFlush(a);
            }
        } catch (DataIntegrityViolationException e) {
            throw new ConflictException("The allocations changed at the same time. Reload and try again");
        }
        return allocationRepository.findAllOfPlan(plan.getId());
    }
}
