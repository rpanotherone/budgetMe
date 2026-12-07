package com.spenticals.budgets.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.budgets.dto.BudgetStatus;
import com.spenticals.budgets.dto.SummaryCategoryResponse;
import com.spenticals.budgets.dto.SummaryResponse;
import com.spenticals.budgets.entity.BudgetAllocation;
import com.spenticals.budgets.repository.BudgetAllocationRepository;
import com.spenticals.budgets.repository.PlanSpendRepository;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.repository.CategoryGroupSettingRepository;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.PeriodType;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.mapper.PlanMapper;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.plans.validator.PlanValidator;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/** The summary arithmetic with mocked repositories: roll-up, outside-allocation spend, status, current resolution. */
@ExtendWith(MockitoExtension.class)
class BudgetSummaryServiceImplTest {

    @Mock
    private GroupAccessService accessService;
    @Mock
    private PlanRepository planRepository;
    @Mock
    private BudgetAllocationRepository allocationRepository;
    @Mock
    private PlanSpendRepository spendRepository;
    @Mock
    private CategoryGroupSettingRepository settingRepository;

    private BudgetSummaryServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private Group group;
    private Plan plan;
    private final List<BudgetAllocation> allocations = new ArrayList<>();
    private final List<PlanSpendRepository.SpendRow> spend = new ArrayList<>();

    @BeforeEach
    void setUp() {
        Clock clock = Clock.fixed(Instant.parse("2026-11-15T10:00:00Z"), ZoneOffset.UTC);
        service = new BudgetSummaryServiceImpl(accessService, planRepository, allocationRepository, spendRepository,
                settingRepository, new PlanValidator(), new PlanMapper(), clock);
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
        plan.setTotalAmount(new BigDecimal("10000.00"));
        lenient().when(planRepository.findInGroup(group.getId(), plan.getId())).thenReturn(Optional.of(plan));
        lenient().when(allocationRepository.findAllOfPlan(plan.getId())).thenAnswer(i -> List.copyOf(allocations));
        lenient().when(settingRepository.findAllOfGroup(group.getId())).thenReturn(List.of());
        lenient().when(spendRepository.spentByCategory(eq(group.getId()), eq(plan.getStartDate()), eq(plan.getEndDate())))
                .thenAnswer(i -> List.copyOf(spend));
    }

    private Category category(String name, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setName(name);
        c.setParent(parent);
        c.setType(TransactionType.EXPENSE);
        c.setSystem(true);
        return c;
    }

    private void allocate(Category c, String amount, Integer pct) {
        BudgetAllocation a = new BudgetAllocation();
        a.setId(UUID.randomUUID());
        a.setPlan(plan);
        a.setCategory(c);
        a.setAllocatedAmount(new BigDecimal(amount));
        a.setAlertThresholdPct(pct);
        allocations.add(a);
    }

    private void spent(Category c, String amount) {
        spend.add(new Row(c == null ? null : c.getId(), c == null || c.getParent() == null ? null : c.getParent().getId(),
                new BigDecimal(amount)));
    }

    private record Row(UUID categoryId, UUID parentId, BigDecimal spent) implements PlanSpendRepository.SpendRow {
        @Override
        public UUID getCategoryId() {
            return categoryId;
        }

        @Override
        public UUID getParentId() {
            return parentId;
        }

        @Override
        public BigDecimal getSpent() {
            return spent;
        }
    }

    private SummaryCategoryResponse row(SummaryResponse s, Category c) {
        return s.categories().stream().filter(r -> r.categoryId().equals(c.getId())).findFirst().orElseThrow();
    }

    @Test
    void emptyPlanHasZeroSpendAndNoRows() {
        SummaryResponse s = service.summary(principal, group.getId(), plan.getId());
        assertThat(s.totalAmount()).isEqualByComparingTo("10000");
        assertThat(s.allocatedAmount()).isEqualByComparingTo("0");
        assertThat(s.unallocatedAmount()).isEqualByComparingTo("10000");
        assertThat(s.spentAmount()).isEqualByComparingTo("0");
        assertThat(s.remainingAmount()).isEqualByComparingTo("10000");
        assertThat(s.percentUsed()).isEqualByComparingTo("0");
        assertThat(s.status()).isEqualTo(BudgetStatus.OK);
        assertThat(s.categories()).isEmpty();
        assertThat(s.spentOutsideAllocations()).isEqualByComparingTo("0");
        verify(accessService).requireMember(eq(group.getId()), any(Principal.class));
    }

    @Test
    void parentRowIncludesItsChildrenButChildRowDoesNotIncludeTheParent() {
        Category transport = category("Transport", null);
        Category fuel = category("Fuel", transport);
        Category cab = category("Cab", transport);
        Category groceries = category("Groceries", null);
        Category milk = category("Milk", groceries);
        allocate(groceries, "1000", null);
        allocate(fuel, "500", null);
        spent(groceries, "100");
        spent(milk, "50.50");   // rolls into the Groceries row
        spent(transport, "70"); // the parent's own spend is not in the Fuel row
        spent(fuel, "200");
        spent(cab, "30");       // a sibling: only in the total
        SummaryResponse s = service.summary(principal, group.getId(), plan.getId());
        assertThat(row(s, groceries).spentAmount()).isEqualByComparingTo("150.50");
        assertThat(row(s, fuel).spentAmount()).isEqualByComparingTo("200");
        assertThat(s.spentAmount()).isEqualByComparingTo("450.50");
        assertThat(s.spentOutsideAllocations()).isEqualByComparingTo("100"); // 70 + 30
        assertThat(s.remainingAmount()).isEqualByComparingTo("9549.50");
        assertThat(s.allocatedAmount()).isEqualByComparingTo("1500");
        assertThat(s.unallocatedAmount()).isEqualByComparingTo("8500");
        assertThat(row(s, fuel).parentCategoryId()).isEqualTo(transport.getId());
    }

    @Test
    void uncategorisedSpendCountsOnlyInTheTotal() {
        Category groceries = category("Groceries", null);
        allocate(groceries, "100", null);
        spent(null, "25");
        SummaryResponse s = service.summary(principal, group.getId(), plan.getId());
        assertThat(s.spentAmount()).isEqualByComparingTo("25");
        assertThat(s.spentOutsideAllocations()).isEqualByComparingTo("25");
        assertThat(row(s, groceries).spentAmount()).isEqualByComparingTo("0");
    }

    @Test
    void rowStatusFollowsThePerAllocationThresholdAndNullMeansEighty() {
        Category a = category("A", null);
        Category b = category("B", null);
        Category c = category("C", null);
        Category d = category("D", null);
        allocate(a, "100", 75);
        allocate(b, "100", 90);
        allocate(c, "100", null);
        allocate(d, "100", 80);
        spent(a, "75");
        spent(b, "89.99");
        spent(c, "80");
        spent(d, "100.01");
        SummaryResponse s = service.summary(principal, group.getId(), plan.getId());
        assertThat(row(s, a).status()).isEqualTo(BudgetStatus.NEARING);
        assertThat(row(s, b).status()).isEqualTo(BudgetStatus.OK);
        assertThat(row(s, c).status()).isEqualTo(BudgetStatus.NEARING);
        assertThat(row(s, c).alertThresholdPct()).isEqualTo(80);
        assertThat(row(s, d).status()).isEqualTo(BudgetStatus.OVER);
        assertThat(row(s, d).remainingAmount()).isEqualByComparingTo("-0.01");
        assertThat(row(s, a).percentUsed()).isEqualByComparingTo("75.00");
    }

    @Test
    void planLevelPercentAndStatusUseTheTotalAndDefaultThreshold() {
        spend.add(new Row(null, null, new BigDecimal("7999.99")));
        assertThat(service.summary(principal, group.getId(), plan.getId()).status()).isEqualTo(BudgetStatus.OK);
        spend.clear();
        spend.add(new Row(null, null, new BigDecimal("8000.00")));
        SummaryResponse s = service.summary(principal, group.getId(), plan.getId());
        assertThat(s.status()).isEqualTo(BudgetStatus.NEARING);
        assertThat(s.percentUsed()).isEqualByComparingTo("80.00");
        spend.clear();
        spend.add(new Row(null, null, new BigDecimal("10000.01")));
        assertThat(service.summary(principal, group.getId(), plan.getId()).status()).isEqualTo(BudgetStatus.OVER);
    }

    @Test
    void zeroTotalGivesNullPercent() {
        plan.setTotalAmount(new BigDecimal("0.00"));
        SummaryResponse s = service.summary(principal, group.getId(), plan.getId());
        assertThat(s.percentUsed()).isNull();
        assertThat(s.status()).isEqualTo(BudgetStatus.OK);
        spend.add(new Row(null, null, new BigDecimal("1")));
        assertThat(service.summary(principal, group.getId(), plan.getId()).status()).isEqualTo(BudgetStatus.OVER);
    }

    @Test
    void effectiveNameIconAndColourComeFromTheGroupsOverride() {
        Category groceries = category("Groceries", null);
        groceries.setIcon("shopping_cart");
        groceries.setColor("#10B981");
        allocate(groceries, "100", null);
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setCategory(groceries);
        s.setDisplayName("Kirana");
        s.setIcon("home");
        s.setColor("#112233");
        when(settingRepository.findAllOfGroup(group.getId())).thenReturn(List.of(s));
        SummaryCategoryResponse r = row(service.summary(principal, group.getId(), plan.getId()), groceries);
        assertThat(r.categoryName()).isEqualTo("Kirana");
        assertThat(r.categoryIcon()).isEqualTo("home");
        assertThat(r.categoryColor()).isEqualTo("#112233");
    }

    @Test
    void unknownPlanIs404() {
        assertThatThrownBy(() -> service.summary(principal, group.getId(), UUID.randomUUID()))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Plan not found");
    }

    @Test
    void currentUsesTheGivenMonthOrTheClockMonthAnd404sWithoutAPlan() {
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 11, 1))).thenReturn(Optional.of(plan));
        assertThat(service.current(principal, group.getId(), null).plan().id()).isEqualTo(plan.getId());   // clock: 2026-11
        assertThat(service.current(principal, group.getId(), "").plan().id()).isEqualTo(plan.getId());
        assertThat(service.current(principal, group.getId(), "2026-11").plan().id()).isEqualTo(plan.getId());
        assertThatThrownBy(() -> service.current(principal, group.getId(), "2026-10"))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(BudgetSummaryServiceImpl.NO_PLAN_MESSAGE);
        assertThatThrownBy(() -> service.current(principal, group.getId(), "2026-13")).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.current(principal, group.getId(), "nov")).isInstanceOf(BadRequestException.class);
    }

    @Test
    void currentSpendIsAskedByGroupAndPeriod() {
        // the spend query is asked for the group and this plan period only (plan_id is not used)
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 11, 1))).thenReturn(Optional.of(plan));
        service.current(principal, group.getId(), "2026-11");
        verify(spendRepository).spentByCategory(group.getId(), LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30));
    }
}
