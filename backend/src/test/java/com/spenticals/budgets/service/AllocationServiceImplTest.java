package com.spenticals.budgets.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.budgets.dto.AllocationListResponse;
import com.spenticals.budgets.dto.AllocationRequest;
import com.spenticals.budgets.dto.BulkAllocationsRequest;
import com.spenticals.budgets.dto.PatchThresholdRequest;
import com.spenticals.budgets.dto.PutAllocationRequest;
import com.spenticals.budgets.entity.BudgetAllocation;
import com.spenticals.budgets.mapper.AllocationMapper;
import com.spenticals.budgets.repository.BudgetAllocationRepository;
import com.spenticals.budgets.validator.BudgetValidator;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.repository.CategoryGroupSettingRepository;
import com.spenticals.categories.repository.CategoryRepository;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.PeriodType;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;

/** Every rule of the allocation service with mocked repositories (no database). */
@ExtendWith(MockitoExtension.class)
class AllocationServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private PlanRepository planRepository;
    @Mock
    private BudgetAllocationRepository allocationRepository;
    @Mock
    private CategoryRepository categoryRepository;
    @Mock
    private CategoryGroupSettingRepository settingRepository;

    private AllocationServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private User user;
    private Group group;
    private Plan plan;
    private final List<Category> scope = new ArrayList<>();
    private final List<CategoryGroupSetting> settings = new ArrayList<>();
    private final List<BudgetAllocation> stored = new ArrayList<>();

    private Category groceries;
    private Category milk;
    private Category transport;
    private Category fuel;
    private Category salary;

    @BeforeEach
    void setUp() {
        service = new AllocationServiceImpl(currentUserService, accessService, planRepository, allocationRepository,
                categoryRepository, settingRepository, new BudgetValidator(), new PlanValidator(), new AllocationMapper());
        user = new User();
        user.setId(UUID.randomUUID());
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        plan = new Plan();
        plan.setId(UUID.randomUUID());
        plan.setGroup(group);
        plan.setName("P");
        plan.setCurrency("INR");
        plan.setPeriodType(PeriodType.MONTHLY);
        plan.setStartDate(LocalDate.of(2026, 11, 1));
        plan.setEndDate(LocalDate.of(2026, 11, 30));
        plan.setTotalAmount(new BigDecimal("1000.00"));

        groceries = system("Groceries", null);
        milk = system("Milk", groceries);
        transport = system("Transport", null);
        fuel = system("Fuel", transport);
        salary = system("Salary", null);
        salary.setType(TransactionType.INCOME);

        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        lenient().when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), any(MemberRole.class)))
                .thenReturn(new GroupAccess(group, null, user));
        lenient().when(accessService.requireMember(eq(group.getId()), any(Principal.class)))
                .thenReturn(new GroupAccess(group, null, user));
        lenient().when(planRepository.findInGroup(group.getId(), plan.getId())).thenReturn(Optional.of(plan));
        lenient().when(categoryRepository.findAllInScope(group.getId())).thenAnswer(i -> List.copyOf(scope));
        lenient().when(settingRepository.findAllOfGroup(group.getId())).thenAnswer(i -> List.copyOf(settings));
        lenient().when(allocationRepository.findAllOfPlan(plan.getId())).thenAnswer(i -> List.copyOf(stored));
        lenient().when(allocationRepository.saveAndFlush(any(BudgetAllocation.class))).thenAnswer(i -> {
            BudgetAllocation a = i.getArgument(0);
            if (a.getId() == null) {
                a.setId(UUID.randomUUID());
                stored.add(a);
            }
            return a;
        });
        lenient().doAnswer(i -> stored.remove((BudgetAllocation) i.getArgument(0))).when(allocationRepository)
                .delete(any(BudgetAllocation.class));
    }

    private Category system(String name, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setName(name);
        c.setParent(parent);
        c.setType(TransactionType.EXPENSE);
        c.setSystem(true);
        scope.add(c);
        return c;
    }

    private Category custom(String name, Category parent) {
        Category c = system(name, parent);
        c.setSystem(false);
        c.setGroup(group);
        return c;
    }

    private void hide(Category c) {
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setCategory(c);
        s.setHidden(true);
        settings.add(s);
    }

    private BudgetAllocation existing(Category c, String amount, Integer pct) {
        BudgetAllocation a = new BudgetAllocation();
        a.setId(UUID.randomUUID());
        a.setPlan(plan);
        a.setCategory(c);
        a.setAllocatedAmount(new BigDecimal(amount));
        a.setAlertThresholdPct(pct);
        a.setPeriodStart(plan.getStartDate());
        a.setPeriodEnd(plan.getEndDate());
        stored.add(a);
        return a;
    }

    private PutAllocationRequest put(String amount) {
        return new PutAllocationRequest(new BigDecimal(amount), null);
    }

    // ---- put ----------------------------------------------------------------------------------------------------------

    @Test
    void putCreatesAnAllocationWithThePlanPeriodAndReportsCreated() {
        var w = service.put(principal, group.getId(), plan.getId(), groceries.getId(), new PutAllocationRequest(new BigDecimal("250.5"), 90));
        assertThat(w.created()).isTrue();
        assertThat(w.allocation().amount()).isEqualByComparingTo("250.50");
        assertThat(w.allocation().alertThresholdPct()).isEqualTo(90);
        assertThat(w.allocation().categoryName()).isEqualTo("Groceries");
        assertThat(stored).hasSize(1);
        assertThat(stored.get(0).getPeriodStart()).isEqualTo(LocalDate.of(2026, 11, 1));
        assertThat(stored.get(0).getPeriodEnd()).isEqualTo(LocalDate.of(2026, 11, 30));
    }

    @Test
    void putOnAnExistingCategoryUpdatesInPlaceAndReportsNotCreated() {
        BudgetAllocation a = existing(groceries, "100.00", 75);
        var w = service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("300"));
        assertThat(w.created()).isFalse();
        assertThat(stored).containsExactly(a);
        assertThat(a.getAllocatedAmount()).isEqualByComparingTo("300");
        assertThat(a.getAlertThresholdPct()).isNull(); // null threshold = default
        assertThat(w.allocation().alertThresholdPct()).isEqualTo(80);
    }

    @Test
    void putValidatesAmountAndThreshold() {
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("0")))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("1.234")))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("10000000.01")))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(),
                new PutAllocationRequest(new BigDecimal("5"), 70))).isInstanceOf(BadRequestException.class);
        assertThat(stored).isEmpty();
        verify(allocationRepository, never()).saveAndFlush(any());
    }

    @Test
    void putRefusesIncomeCategoriesUnknownCategoriesAndOtherGroupsCategories() {
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), salary.getId(), put("5")))
                .isInstanceOf(BadRequestException.class).hasMessage(AllocationServiceImpl.EXPENSE_ONLY_MESSAGE);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), UUID.randomUUID(), put("5")))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(AllocationServiceImpl.CATEGORY_NOT_FOUND_MESSAGE);
        // a category of another group is simply not in the scope returned for this group
        assertThat(stored).isEmpty();
    }

    @Test
    void newAllocationOnAnArchivedOrHiddenCategoryIsA409ButAnExistingOneMayStay() {
        Category pets = custom("Pets", null);
        pets.setArchivedAt(OffsetDateTime.now());
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), pets.getId(), put("5")))
                .isInstanceOf(ConflictException.class).hasMessage(AllocationServiceImpl.CATEGORY_ARCHIVED_MESSAGE);
        hide(transport);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), transport.getId(), put("5")))
                .isInstanceOf(ConflictException.class).hasMessage(AllocationServiceImpl.CATEGORY_HIDDEN_MESSAGE);
        // a child of a hidden parent counts as hidden
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), fuel.getId(), put("5")))
                .isInstanceOf(ConflictException.class).hasMessage(AllocationServiceImpl.CATEGORY_HIDDEN_MESSAGE);
        // existing allocations of archived/hidden categories can still be changed
        existing(pets, "10.00", null);
        existing(transport, "10.00", null);
        assertThat(service.put(principal, group.getId(), plan.getId(), pets.getId(), put("20")).created()).isFalse();
        assertThat(service.put(principal, group.getId(), plan.getId(), transport.getId(), put("20")).created()).isFalse();
    }

    @Test
    void sumMayEqualButNotExceedTheTotal() {
        existing(groceries, "600.00", null);
        assertThat(service.put(principal, group.getId(), plan.getId(), transport.getId(), put("400")).created()).isTrue();
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("600.01")))
                .isInstanceOf(ConflictException.class).hasMessageContaining("more than the plan total");
        assertThat(stored).hasSize(2);
    }

    @Test
    void sumOverTheTotalNamesBothFigures() {
        plan.setTotalAmount(new BigDecimal("100.00"));
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("100.01")))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("INR 100.01").hasMessageContaining("INR 100.00");
    }

    @Test
    void parentAndChildCannotBothBeAllocatedInEitherOrder() {
        existing(groceries, "10.00", null);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), milk.getId(), put("5")))
                .isInstanceOf(ConflictException.class).hasMessageContaining("'Groceries'").hasMessageContaining("'Milk'");
        existing(fuel, "10.00", null);
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), transport.getId(), put("5")))
                .isInstanceOf(ConflictException.class).hasMessageContaining("cannot both");
        assertThat(stored).hasSize(2);
    }

    @Test
    void twoChildrenOfTheSameParentAreAllowed() {
        Category other = system("Cab", transport);
        existing(fuel, "10.00", null);
        assertThat(service.put(principal, group.getId(), plan.getId(), other.getId(), put("5")).created()).isTrue();
    }

    @Test
    void archivedPlanAndUnknownPlanAreRefused() {
        plan.setArchivedAt(OffsetDateTime.now());
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("5")))
                .isInstanceOf(ConflictException.class).hasMessage(AllocationServiceImpl.ARCHIVED_PLAN_MESSAGE);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), plan.getId(), groceries.getId()))
                .isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(), null))).isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.patchThreshold(principal, group.getId(), plan.getId(), groceries.getId(),
                new PatchThresholdRequest(90))).isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.put(principal, group.getId(), UUID.randomUUID(), groceries.getId(), put("5")))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(AllocationServiceImpl.PLAN_NOT_FOUND_MESSAGE);
    }

    @Test
    void writesNeedEditorAndReadsNeedMembership() {
        when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), eq(MemberRole.EDITOR)))
                .thenThrow(new ForbiddenException("no"));
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("5")))
                .isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), plan.getId(), groceries.getId()))
                .isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.patchThreshold(principal, group.getId(), plan.getId(), groceries.getId(),
                new PatchThresholdRequest(90))).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(), null))).isInstanceOf(ForbiddenException.class);
        verify(allocationRepository, never()).saveAndFlush(any());

        when(accessService.requireMember(eq(group.getId()), any(Principal.class))).thenThrow(new ResourceNotFoundException("Group not found"));
        assertThatThrownBy(() -> service.list(principal, group.getId(), plan.getId()))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Group not found");
    }

    @Test
    void dataIntegrityFailureBecomesA409() {
        doThrow(new DataIntegrityViolationException("x")).when(allocationRepository).saveAndFlush(any(BudgetAllocation.class));
        assertThatThrownBy(() -> service.put(principal, group.getId(), plan.getId(), groceries.getId(), put("5")))
                .isInstanceOf(ConflictException.class);
    }

    // ---- threshold / delete / list --------------------------------------------------------------------------------------

    @Test
    void patchThresholdChangesOnlyTheThreshold() {
        BudgetAllocation a = existing(groceries, "100.00", null);
        var r = service.patchThreshold(principal, group.getId(), plan.getId(), groceries.getId(), new PatchThresholdRequest(75));
        assertThat(a.getAlertThresholdPct()).isEqualTo(75);
        assertThat(a.getAllocatedAmount()).isEqualByComparingTo("100");
        assertThat(r.alertThresholdPct()).isEqualTo(75);
        assertThatThrownBy(() -> service.patchThreshold(principal, group.getId(), plan.getId(), groceries.getId(), new PatchThresholdRequest(85)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.patchThreshold(principal, group.getId(), plan.getId(), transport.getId(), new PatchThresholdRequest(90)))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(AllocationServiceImpl.ALLOCATION_NOT_FOUND_MESSAGE);
    }

    @Test
    void deleteRemovesTheAllocationOr404() {
        existing(groceries, "100.00", null);
        service.delete(principal, group.getId(), plan.getId(), groceries.getId());
        assertThat(stored).isEmpty();
        assertThatThrownBy(() -> service.delete(principal, group.getId(), plan.getId(), groceries.getId()))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void listShowsEffectiveNamesAndUnallocated() {
        existing(groceries, "300.00", 90);
        existing(transport, "100.50", null);
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setCategory(groceries);
        s.setDisplayName("Kirana");
        settings.add(s);
        AllocationListResponse r = service.list(principal, group.getId(), plan.getId());
        assertThat(r.allocatedAmount()).isEqualByComparingTo("400.50");
        assertThat(r.unallocatedAmount()).isEqualByComparingTo("599.50");
        assertThat(r.allocations()).extracting("categoryName").containsExactly("Kirana", "Transport");
        assertThat(r.allocations().get(1).alertThresholdPct()).isEqualTo(80);
    }

    // ---- bulk ---------------------------------------------------------------------------------------------------------

    private static AllocationRequest req(Category c, String amount) {
        return new AllocationRequest(c.getId(), new BigDecimal(amount), null);
    }

    @Test
    void bulkReplaceDropsMissingCategoriesUpdatesKeptOnesAndAddsNewOnes() {
        BudgetAllocation keep = existing(groceries, "100.00", 90);
        BudgetAllocation drop = existing(transport, "100.00", null);
        AllocationListResponse r = service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(groceries, "200"), req(system("Dining", null), "50")), null));
        assertThat(stored).hasSize(2).contains(keep).doesNotContain(drop);
        assertThat(keep.getAllocatedAmount()).isEqualByComparingTo("200");
        assertThat(keep.getAlertThresholdPct()).isNull(); // the request said null: default
        assertThat(r.allocations()).hasSize(2);
        assertThat(r.allocatedAmount()).isEqualByComparingTo("250");
    }

    @Test
    void bulkReplaceRejectsDuplicatesTotalOverrunTreeClashesAndBadCategoriesWithoutWriting() {
        existing(groceries, "100.00", null);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(groceries, "1"), req(groceries, "2")), null)))
                .isInstanceOf(BadRequestException.class).hasMessage(AllocationServiceImpl.DUPLICATE_MESSAGE);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(groceries, "600"), req(transport, "401")), null)))
                .isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(groceries, "1"), req(milk, "2")), null)))
                .isInstanceOf(ConflictException.class).hasMessageContaining("cannot both");
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(salary, "1")), null))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(new AllocationRequest(UUID.randomUUID(), BigDecimal.ONE, null)), null)))
                .isInstanceOf(ResourceNotFoundException.class);
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(new AllocationRequest(groceries.getId(), BigDecimal.ONE, 50)), null)))
                .isInstanceOf(BadRequestException.class);
        verify(allocationRepository, never()).delete(any(BudgetAllocation.class));
        verify(planRepository, never()).saveAndFlush(any(Plan.class));
        assertThat(stored).hasSize(1);
        assertThat(stored.get(0).getAllocatedAmount()).isEqualByComparingTo("100");
    }

    @Test
    void bulkReplaceChecksTheNewTotalAndSavesItWithTheAllocations() {
        when(planRepository.saveAndFlush(any(Plan.class))).thenAnswer(i -> i.getArgument(0));
        // old total 1000: 1500 would be too much, but the request raises the total to 2000 in the same call
        service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(groceries, "1500")), new BigDecimal("2000")));
        assertThat(plan.getTotalAmount()).isEqualByComparingTo("2000");
        // lowering the total below the new set fails and keeps the old total
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(req(groceries, "1500")), new BigDecimal("1000"))))
                .isInstanceOf(ConflictException.class);
        assertThat(plan.getTotalAmount()).isEqualByComparingTo("2000");
        // an invalid total is a 400
        assertThatThrownBy(() -> service.replaceAll(principal, group.getId(), plan.getId(),
                new BulkAllocationsRequest(List.of(), new BigDecimal("-1")))).isInstanceOf(BadRequestException.class);
    }

    @Test
    void emptyBulkClearsEverything() {
        existing(groceries, "100.00", null);
        existing(transport, "100.00", null);
        AllocationListResponse r = service.replaceAll(principal, group.getId(), plan.getId(), new BulkAllocationsRequest(List.of(), null));
        assertThat(stored).isEmpty();
        assertThat(r.allocations()).isEmpty();
        assertThat(r.unallocatedAmount()).isEqualByComparingTo("1000");
    }

    // ---- copy ---------------------------------------------------------------------------------------------------------

    @Test
    void copySkipsArchivedHiddenAndIncomeCategoriesAndKeepsAmountsAndThresholds() {
        Plan target = new Plan();
        target.setId(UUID.randomUUID());
        target.setGroup(group);
        target.setStartDate(LocalDate.of(2026, 12, 1));
        target.setEndDate(LocalDate.of(2026, 12, 31));
        target.setTotalAmount(new BigDecimal("1000.00"));
        Category pets = custom("Pets", null);
        Category cab = system("Cab", null);
        existing(groceries, "300.00", 90);
        existing(pets, "100.00", null);
        existing(cab, "50.00", null);
        pets.setArchivedAt(OffsetDateTime.now());
        hide(cab);
        List<BudgetAllocation> targetStored = new ArrayList<>();
        when(allocationRepository.findAllOfPlan(target.getId())).thenAnswer(i -> List.copyOf(targetStored));
        doAnswer(i -> {
            BudgetAllocation a = i.getArgument(0);
            if (a.getId() == null) {
                a.setId(UUID.randomUUID());
                targetStored.add(a);
            }
            return a;
        }).when(allocationRepository).saveAndFlush(any(BudgetAllocation.class));
        var result = service.copyAllocations(new GroupAccess(group, null, user), plan, target);
        assertThat(result.copied()).isEqualTo(1);
        assertThat(result.skipped()).isEqualTo(2);
        assertThat(targetStored).hasSize(1);
        BudgetAllocation copy = targetStored.get(0);
        assertThat(copy.getCategory()).isSameAs(groceries);
        assertThat(copy.getAllocatedAmount()).isEqualByComparingTo("300");
        assertThat(copy.getAlertThresholdPct()).isEqualTo(90);
        assertThat(copy.getPlan()).isSameAs(target);
        assertThat(copy.getPeriodStart()).isEqualTo(LocalDate.of(2026, 12, 1));
        assertThat(copy.getPeriodEnd()).isEqualTo(LocalDate.of(2026, 12, 31));
    }

    @Test
    void copyFailsWhenTheCopiedAllocationsDoNotFitTheNewTotal() {
        Plan target = new Plan();
        target.setId(UUID.randomUUID());
        target.setGroup(group);
        target.setStartDate(LocalDate.of(2026, 12, 1));
        target.setEndDate(LocalDate.of(2026, 12, 31));
        target.setTotalAmount(new BigDecimal("100.00"));
        existing(groceries, "300.00", null);
        when(allocationRepository.findAllOfPlan(target.getId())).thenReturn(List.of());
        assertThatThrownBy(() -> service.copyAllocations(new GroupAccess(group, null, user), plan, target))
                .isInstanceOf(ConflictException.class);
    }
}
