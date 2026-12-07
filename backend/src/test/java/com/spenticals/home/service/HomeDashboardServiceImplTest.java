package com.spenticals.home.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import com.spenticals.budgets.dto.BudgetStatus;
import com.spenticals.budgets.dto.SummaryCategoryResponse;
import com.spenticals.budgets.dto.SummaryResponse;
import com.spenticals.budgets.repository.PlanSpendRepository;
import com.spenticals.budgets.service.BudgetSummaryService;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.service.CategoryScopeLoader;
import com.spenticals.categories.service.CategoryScopeLoader.Scope;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.home.dto.HomeDashboardResponse;
import com.spenticals.plans.dto.PlanResponse;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.transactions.entity.Transaction;
import com.spenticals.transactions.mapper.TransactionMapper;
import com.spenticals.transactions.repository.TransactionQueries;
import com.spenticals.transactions.repository.TransactionQueries.Filter;
import com.spenticals.transactions.repository.TransactionQueries.TypeTotal;
import com.spenticals.users.entity.User;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/** The dashboard assembly with mocked collaborators: totals, roll-up, top 5, alerts, no plan, month handling. */
@ExtendWith(MockitoExtension.class)
class HomeDashboardServiceImplTest {

    @Mock
    private GroupAccessService accessService;
    @Mock
    private BudgetSummaryService summaryService;
    @Mock
    private PlanSpendRepository spendRepository;
    @Mock
    private TransactionQueries queries;
    @Mock
    private CategoryScopeLoader scopeLoader;

    private HomeDashboardServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private Group group;
    private User user;
    private final Map<UUID, Category> byId = new HashMap<>();
    private final List<PlanSpendRepository.SpendRow> spend = new ArrayList<>();
    private final List<TypeTotal> totals = new ArrayList<>();
    private final List<Transaction> recent = new ArrayList<>();
    private Optional<SummaryResponse> summary = Optional.empty();

    @BeforeEach
    void setUp() {
        Clock clock = Clock.fixed(Instant.parse("2026-11-15T10:00:00Z"), ZoneOffset.UTC);
        service = new HomeDashboardServiceImpl(accessService, summaryService, spendRepository, queries, scopeLoader,
                new TransactionMapper(), new PlanValidator(), clock);
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        user = new User();
        user.setId(UUID.randomUUID());
        user.setFullName("Me");
        GroupMember m = new GroupMember();
        m.setRole(MemberRole.VIEWER);
        lenient().when(accessService.requireMember(eq(group.getId()), any(Principal.class)))
                .thenReturn(new GroupAccess(group, m, user));
        lenient().when(scopeLoader.load(group.getId()))
                .thenAnswer(i -> new Scope(List.copyOf(byId.values()), byId, new HashMap<UUID, CategoryGroupSetting>()));
        lenient().when(summaryService.summaryOfMonth(eq(group.getId()), any(YearMonth.class))).thenAnswer(i -> summary);
        lenient().when(spendRepository.spentByCategory(eq(group.getId()), any(LocalDate.class), any(LocalDate.class)))
                .thenAnswer(i -> List.copyOf(spend));
        lenient().when(queries.totals(any(Filter.class))).thenAnswer(i -> List.copyOf(totals));
        lenient().when(queries.page(any(Filter.class), eq(0), eq(5))).thenAnswer(i -> List.copyOf(recent));
    }

    private Category category(String name, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setName(name);
        c.setParent(parent);
        c.setType(TransactionType.EXPENSE);
        c.setSystem(true);
        byId.put(c.getId(), c);
        return c;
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

    private SummaryCategoryResponse allocRow(Category c, String allocated, String spentAmount, String pct, int threshold,
            BudgetStatus status) {
        return new SummaryCategoryResponse(UUID.randomUUID(), c.getId(), null, c.getName(), null, null,
                new BigDecimal(allocated), new BigDecimal(spentAmount), new BigDecimal(allocated).subtract(new BigDecimal(spentAmount)),
                new BigDecimal(pct), threshold, status);
    }

    private void plan(List<SummaryCategoryResponse> rows) {
        PlanResponse p = new PlanResponse(UUID.randomUUID(), group.getId(), "Nov", "INR", "MONTHLY", "2026-11", 2026, 11,
                LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30), new BigDecimal("1000.00"), BigDecimal.ZERO,
                new BigDecimal("1000.00"), rows.size(), false, null, null);
        summary = Optional.of(new SummaryResponse(p, new BigDecimal("1000.00"), BigDecimal.ZERO, new BigDecimal("1000.00"),
                new BigDecimal("400.00"), new BigDecimal("600.00"), new BigDecimal("40.00"), BudgetStatus.OK,
                BigDecimal.ZERO, rows));
    }

    @Test
    void noPlanGivesNullBudgetNoAlertsAndStillTotalsAndTopCategories() {
        Category food = category("Food", null);
        spent(food, "50.00");
        totals.add(new TypeTotal(TransactionType.EXPENSE, 1, new BigDecimal("50.00")));
        totals.add(new TypeTotal(TransactionType.INCOME, 1, new BigDecimal("200.00")));

        HomeDashboardResponse r = service.dashboard(principal, group.getId(), "2026-11");

        assertThat(r.month()).isEqualTo("2026-11");
        assertThat(r.budget()).isNull();
        assertThat(r.alerts()).isEmpty();
        assertThat(r.totals().income()).isEqualByComparingTo("200.00");
        assertThat(r.totals().expense()).isEqualByComparingTo("50.00");
        assertThat(r.totals().net()).isEqualByComparingTo("150.00");
        assertThat(r.topCategories()).hasSize(1);
        assertThat(r.topCategories().get(0).allocatedAmount()).isNull();
        assertThat(r.topCategories().get(0).status()).isNull();
        assertThat(r.topCategories().get(0).percentUsed()).isNull();
    }

    @Test
    void emptyMonthIsAllZeros() {
        HomeDashboardResponse r = service.dashboard(principal, group.getId(), "2026-05");
        assertThat(r.totals().income()).isEqualByComparingTo("0");
        assertThat(r.totals().expense()).isEqualByComparingTo("0");
        assertThat(r.totals().net()).isEqualByComparingTo("0");
        assertThat(r.topCategories()).isEmpty();
        assertThat(r.recent()).isEmpty();
        assertThat(r.alerts()).isEmpty();
    }

    @Test
    void netIsNegativeWhenExpenseExceedsIncome() {
        totals.add(new TypeTotal(TransactionType.EXPENSE, 2, new BigDecimal("300.00")));
        totals.add(new TypeTotal(TransactionType.INCOME, 1, new BigDecimal("100.00")));
        assertThat(service.dashboard(principal, group.getId(), "2026-11").totals().net()).isEqualByComparingTo("-200.00");
    }

    @Test
    void childSpendIsRolledUpIntoTheParentAndUncategorisedIsSkipped() {
        Category groceries = category("Groceries", null);
        Category milk = category("Milk", groceries);
        Category fuel = category("Fuel", null);
        spent(groceries, "100.00");
        spent(milk, "30.00");
        spent(fuel, "120.00");
        spent(null, "999.00");

        var top = service.dashboard(principal, group.getId(), "2026-11").topCategories();

        assertThat(top).extracting("categoryName").containsExactly("Groceries", "Fuel");
        assertThat(top.get(0).spentAmount()).isEqualByComparingTo("130.00");
    }

    @Test
    void onlyTheFiveBiggestCategoriesAreReturnedInOrder() {
        for (int i = 1; i <= 7; i++) {
            spent(category("C" + i, null), String.valueOf(i * 10) + ".00");
        }
        var top = service.dashboard(principal, group.getId(), "2026-11").topCategories();
        assertThat(top).extracting("categoryName").containsExactly("C7", "C6", "C5", "C4", "C3");
    }

    @Test
    void allocatedTopCategoryCarriesPlanFiguresAndAlertsListNearingAndOverWorstFirst() {
        Category groceries = category("Groceries", null);
        Category fuel = category("Fuel", null);
        Category dining = category("Dining", null);
        Category rent = category("Rent", null);
        spent(groceries, "90.00");
        plan(List.of(allocRow(groceries, "100.00", "90.00", "90.00", 80, BudgetStatus.NEARING),
                allocRow(fuel, "100.00", "150.00", "150.00", 80, BudgetStatus.OVER),
                allocRow(dining, "100.00", "10.00", "10.00", 80, BudgetStatus.OK),
                allocRow(rent, "100.00", "95.00", "95.00", 75, BudgetStatus.NEARING)));

        HomeDashboardResponse r = service.dashboard(principal, group.getId(), "2026-11");

        assertThat(r.budget().totalAmount()).isEqualByComparingTo("1000.00");
        assertThat(r.budget().spentAmount()).isEqualByComparingTo("400.00");
        assertThat(r.budget().remainingAmount()).isEqualByComparingTo("600.00");
        assertThat(r.budget().percentUsed()).isEqualByComparingTo("40.00");
        assertThat(r.budget().status()).isEqualTo(BudgetStatus.OK);
        assertThat(r.budget().planName()).isEqualTo("Nov");
        assertThat(r.topCategories().get(0).allocatedAmount()).isEqualByComparingTo("100.00");
        assertThat(r.topCategories().get(0).status()).isEqualTo(BudgetStatus.NEARING);
        assertThat(r.topCategories().get(0).alertThresholdPct()).isEqualTo(80);
        assertThat(r.alerts()).extracting("categoryName").containsExactly("Fuel", "Rent", "Groceries");
        assertThat(r.alerts().get(0).status()).isEqualTo(BudgetStatus.OVER);
        assertThat(r.alerts().get(1).alertThresholdPct()).isEqualTo(75);
        assertThat(r.alerts().get(1).spentAmount()).isEqualByComparingTo("95.00");
        assertThat(r.alerts().get(1).allocatedAmount()).isEqualByComparingTo("100.00");
    }

    @Test
    void recentRowsCarryCategoryCreatorAndCanModify() {
        Category food = category("Food", null);
        Transaction t = new Transaction();
        t.setId(UUID.randomUUID());
        t.setGroup(group);
        t.setUser(user);
        t.setCategory(food);
        t.setType(TransactionType.EXPENSE);
        t.setAmount(new BigDecimal("12.50"));
        t.setTxnDate(LocalDate.of(2026, 11, 3));
        recent.add(t);

        var r = service.dashboard(principal, group.getId(), "2026-11").recent();

        assertThat(r).hasSize(1);
        assertThat(r.get(0).categoryName()).isEqualTo("Food");
        assertThat(r.get(0).createdBy().name()).isEqualTo("Me");
        assertThat(r.get(0).canModify()).isFalse(); // VIEWER
    }

    @Test
    void monthDefaultsToTheCurrentServerMonthAndIsValidated() {
        assertThat(service.dashboard(principal, group.getId(), null).month()).isEqualTo("2026-11");
        assertThat(service.dashboard(principal, group.getId(), " ").month()).isEqualTo("2026-11");
        assertThatThrownBy(() -> service.dashboard(principal, group.getId(), "2026-13"))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.dashboard(principal, group.getId(), "nov"))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void nonMemberGets404BeforeAnythingIsRead() {
        UUID other = UUID.randomUUID();
        org.mockito.Mockito.when(accessService.requireMember(eq(other), any(Principal.class)))
                .thenThrow(new ResourceNotFoundException(GroupAccessService.NOT_FOUND_MESSAGE));
        assertThatThrownBy(() -> service.dashboard(principal, other, "2026-11"))
                .isInstanceOf(ResourceNotFoundException.class);
        verify(queries, never()).totals(any());
        verify(spendRepository, never()).spentByCategory(any(), any(), any());
    }
}
