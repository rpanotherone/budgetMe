package com.spenticals.transactions.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.service.CategoryScopeLoader;
import com.spenticals.categories.service.CategoryScopeLoader.Scope;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.transactions.dto.CreateTransactionRequest;
import com.spenticals.transactions.dto.TransactionListQuery;
import com.spenticals.transactions.dto.TransactionPageResponse;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.dto.TransactionSummaryResponse;
import com.spenticals.transactions.dto.UpdateTransactionRequest;
import com.spenticals.transactions.entity.Transaction;
import com.spenticals.transactions.mapper.TransactionMapper;
import com.spenticals.transactions.repository.TransactionQueries;
import com.spenticals.transactions.repository.TransactionQueries.CategoryTypeTotal;
import com.spenticals.transactions.repository.TransactionQueries.DayTypeTotal;
import com.spenticals.transactions.repository.TransactionQueries.Filter;
import com.spenticals.transactions.repository.TransactionQueries.TypeTotal;
import com.spenticals.transactions.repository.TransactionRepository;
import com.spenticals.transactions.validator.TransactionValidator;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.orm.ObjectOptimisticLockingFailureException;

/** Every rule of the transaction service with mocked repositories (no database). */
@ExtendWith(MockitoExtension.class)
class TransactionServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private TransactionRepository repository;
    @Mock
    private TransactionQueries queries;
    @Mock
    private PlanRepository planRepository;
    @Mock
    private CategoryScopeLoader scopeLoader;

    private TransactionServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private User user;
    private User other;
    private Group group;
    private Category groceries;
    private Category salary;
    private final Map<UUID, Category> byId = new HashMap<>();
    private final Map<UUID, CategoryGroupSetting> settings = new HashMap<>();

    @BeforeEach
    void setUp() {
        Clock clock = Clock.fixed(Instant.parse("2026-11-30T10:00:00Z"), ZoneOffset.UTC);
        service = new TransactionServiceImpl(currentUserService, accessService, repository, queries, planRepository,
                scopeLoader, new TransactionValidator(), new TransactionMapper(), clock);
        user = user("Me");
        other = user("Someone");
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        groceries = category("Groceries", TransactionType.EXPENSE, null);
        salary = category("Salary", TransactionType.INCOME, null);
        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        lenient().when(scopeLoader.load(group.getId())).thenAnswer(i -> new Scope(List.copyOf(byId.values()), byId, settings));
        lenient().when(repository.saveAndFlush(any(Transaction.class))).thenAnswer(i -> {
            Transaction t = i.getArgument(0);
            if (t.getId() == null) {
                t.setId(UUID.randomUUID());
                t.setVersion(0L);
            }
            return t;
        });
        lenient().when(planRepository.findActiveByMonth(any(), any())).thenReturn(Optional.empty());
        as(MemberRole.EDITOR);
    }

    private void as(MemberRole role) {
        GroupMember m = new GroupMember();
        m.setRole(role);
        GroupAccess access = new GroupAccess(group, m, user);
        lenient().when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), any(MemberRole.class))).thenAnswer(i -> {
            if (!role.isAtLeast(i.getArgument(2))) {
                throw new ForbiddenException(GroupAccessService.FORBIDDEN_MESSAGE);
            }
            return access;
        });
        lenient().when(accessService.requireMember(eq(group.getId()), any(Principal.class))).thenReturn(access);
    }

    private User user(String name) {
        User u = new User();
        u.setId(UUID.randomUUID());
        u.setFullName(name);
        u.setEmail(name + "@example.com");
        return u;
    }

    private Category category(String name, TransactionType type, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setName(name);
        c.setType(type);
        c.setParent(parent);
        byId.put(c.getId(), c);
        return c;
    }

    private CreateTransactionRequest create(String type, String amount, UUID categoryId, LocalDate date, String description) {
        return new CreateTransactionRequest(type, new BigDecimal(amount), categoryId, date, description);
    }

    private Transaction row(User owner, int version) {
        Transaction t = new Transaction();
        t.setId(UUID.randomUUID());
        t.setGroup(group);
        t.setUser(owner);
        t.setCategory(groceries);
        t.setType(TransactionType.EXPENSE);
        t.setAmount(new BigDecimal("10.00"));
        t.setTxnDate(LocalDate.of(2026, 11, 10));
        t.setVersion((long) version);
        lenient().when(repository.findInGroup(group.getId(), t.getId())).thenReturn(Optional.of(t));
        return t;
    }

    private UpdateTransactionRequest update(long version, String type, String amount, UUID categoryId, LocalDate date,
            String description) {
        return new UpdateTransactionRequest(version, type, amount == null ? null : new BigDecimal(amount), categoryId, date,
                description);
    }

    // ---- create ---------------------------------------------------------------------------------------------------

    @Test
    void createSetsGroupCreatorTypeAmountDateDescriptionAndCategory() {
        TransactionResponse r = service.create(principal, group.getId(),
                create("expense", "250.5", groceries.getId(), LocalDate.of(2026, 11, 10), "  milk "));
        ArgumentCaptor<Transaction> saved = ArgumentCaptor.forClass(Transaction.class);
        verify(repository).saveAndFlush(saved.capture());
        Transaction t = saved.getValue();
        assertThat(t.getGroup()).isSameAs(group);
        assertThat(t.getUser()).isSameAs(user);
        assertThat(t.getType()).isEqualTo(TransactionType.EXPENSE);
        assertThat(t.getAmount()).hasToString("250.50");
        assertThat(t.getDescription()).isEqualTo("milk");
        assertThat(t.getCategory()).isSameAs(groceries);
        assertThat(t.getRecurrenceRule()).isNull();
        assertThat(t.isRecurring()).isFalse();
        assertThat(r.createdBy().id()).isEqualTo(user.getId());
        assertThat(r.createdBy().name()).isEqualTo("Me");
        assertThat(r.canModify()).isTrue();
        assertThat(r.categoryName()).isEqualTo("Groceries");
    }

    @Test
    void createRequiresEditorAndAViewerIsForbidden() {
        as(MemberRole.VIEWER);
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                create("EXPENSE", "5", groceries.getId(), LocalDate.of(2026, 11, 10), null)))
                .isInstanceOf(ForbiddenException.class);
        verify(repository, never()).saveAndFlush(any());
        as(MemberRole.ADMIN);
        service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), LocalDate.of(2026, 11, 10), null));
        verify(repository).saveAndFlush(any());
    }

    @Test
    void expenseLinksTheActivePlanOfTheMonthAndIncomeNeverLooksOneUp() {
        Plan plan = new Plan();
        plan.setId(UUID.randomUUID());
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 11, 1))).thenReturn(Optional.of(plan));
        TransactionResponse r = service.create(principal, group.getId(),
                create("EXPENSE", "5", groceries.getId(), LocalDate.of(2026, 11, 30), null));
        assertThat(r.planId()).isEqualTo(plan.getId());
        TransactionResponse noPlan = service.create(principal, group.getId(),
                create("EXPENSE", "5", groceries.getId(), LocalDate.of(2026, 12, 1), null));
        assertThat(noPlan.planId()).isNull();
        verify(planRepository).findActiveByMonth(group.getId(), LocalDate.of(2026, 12, 1));

        org.mockito.Mockito.clearInvocations(planRepository);
        TransactionResponse income = service.create(principal, group.getId(),
                create("INCOME", "5", salary.getId(), LocalDate.of(2026, 11, 30), null));
        assertThat(income.planId()).isNull();
        verifyNoInteractions(planRepository);
    }

    @Test
    void createValidatesInputBeforeTouchingTheDatabase() {
        LocalDate d = LocalDate.of(2026, 11, 10);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("X", "5", groceries.getId(), d, null))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "0", groceries.getId(), d, null))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "1.234", groceries.getId(), d, null))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), LocalDate.of(1999, 1, 1), null))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), LocalDate.of(2027, 12, 1), null))).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), d, "a".repeat(501)))).isInstanceOf(BadRequestException.class);
        assertThat(service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), LocalDate.of(2027, 11, 30), null))).isNotNull(); // exactly one year ahead
        verify(repository).saveAndFlush(any()); // only the last call got through
    }

    @Test
    void categoryMustBeInScopeOfTheMatchingTypeNotArchivedAndNotHidden() {
        LocalDate d = LocalDate.of(2026, 11, 10);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", UUID.randomUUID(), d, null)))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Category not found");
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", salary.getId(), d, null)))
                .isInstanceOf(BadRequestException.class).hasMessage("An expense needs an EXPENSE category");
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("INCOME", "5", groceries.getId(), d, null)))
                .isInstanceOf(BadRequestException.class).hasMessage("An income needs an INCOME category");

        groceries.setArchivedAt(java.time.OffsetDateTime.now());
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), d, null)))
                .isInstanceOf(ConflictException.class).hasMessageContaining("archived");
        groceries.setArchivedAt(null);

        hide(groceries);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", groceries.getId(), d, null)))
                .isInstanceOf(ConflictException.class).hasMessageContaining("hidden");
        settings.clear();

        Category milk = category("Milk", TransactionType.EXPENSE, groceries);
        hide(groceries); // parent hidden hides the child
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("EXPENSE", "5", milk.getId(), d, null)))
                .isInstanceOf(ConflictException.class).hasMessageContaining("hidden");
        settings.clear();
        assertThat(service.create(principal, group.getId(), create("EXPENSE", "5", milk.getId(), d, null)).parentCategoryId())
                .isEqualTo(groceries.getId());
        verify(repository).saveAndFlush(any());
    }

    private void hide(Category c) {
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setCategory(c);
        s.setHidden(true);
        settings.put(c.getId(), s);
    }

    @Test
    void responseUsesTheGroupsOverrideOfASystemCategoryName() {
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setCategory(groceries);
        s.setDisplayName("Kirana");
        settings.put(groceries.getId(), s);
        TransactionResponse r = service.create(principal, group.getId(),
                create("EXPENSE", "5", groceries.getId(), LocalDate.of(2026, 11, 10), null));
        assertThat(r.categoryName()).isEqualTo("Kirana"); // groceries has no group = system row
    }

    // ---- update ---------------------------------------------------------------------------------------------------

    @Test
    void anEditorChangesOnlyOwnRowsAnAdminAnyRow() {
        Transaction mine = row(user, 0);
        Transaction theirs = row(other, 0);
        assertThat(service.update(principal, group.getId(), mine.getId(), update(0, null, "11", null, null, null)).amount())
                .isEqualByComparingTo("11");
        assertThatThrownBy(() -> service.update(principal, group.getId(), theirs.getId(), update(0, null, "11", null, null, null)))
                .isInstanceOf(ForbiddenException.class).hasMessage("You can only change your own transactions");
        assertThat(theirs.getAmount()).isEqualByComparingTo("10");
        assertThatThrownBy(() -> service.delete(principal, group.getId(), theirs.getId())).isInstanceOf(ForbiddenException.class);
        assertThat(theirs.isDeleted()).isFalse();

        as(MemberRole.ADMIN);
        assertThat(service.update(principal, group.getId(), theirs.getId(), update(0, null, "12", null, null, null)).amount())
                .isEqualByComparingTo("12");
        Transaction legacy = row(null, 0); // a row without creator: only an admin may change it
        assertThat(service.update(principal, group.getId(), legacy.getId(), update(0, null, "13", null, null, null)).createdBy()).isNull();
        as(MemberRole.EDITOR);
        assertThatThrownBy(() -> service.update(principal, group.getId(), legacy.getId(), update(0, null, "14", null, null, null)))
                .isInstanceOf(ForbiddenException.class);
    }

    @Test
    void aViewerCannotUpdateOrDeleteAndAMissingRowIs404() {
        Transaction mine = row(user, 0);
        as(MemberRole.VIEWER);
        assertThatThrownBy(() -> service.update(principal, group.getId(), mine.getId(), update(0, null, "11", null, null, null)))
                .isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), mine.getId())).isInstanceOf(ForbiddenException.class);
        as(MemberRole.EDITOR);
        UUID ghost = UUID.randomUUID();
        when(repository.findInGroup(group.getId(), ghost)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.update(principal, group.getId(), ghost, update(0, null, "11", null, null, null)))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Transaction not found");
        assertThatThrownBy(() -> service.delete(principal, group.getId(), ghost)).isInstanceOf(ResourceNotFoundException.class);
        assertThatThrownBy(() -> service.get(principal, group.getId(), ghost)).isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void aStaleVersionIs409AndChangesNothing() {
        Transaction t = row(user, 3);
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(2, null, "99", null, null, null)))
                .isInstanceOf(ConflictException.class).hasMessageContaining("changed by someone else");
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(4, null, "99", null, null, null)))
                .isInstanceOf(ConflictException.class);
        assertThat(t.getAmount()).isEqualByComparingTo("10");
        verify(repository, never()).saveAndFlush(any());
        assertThat(service.update(principal, group.getId(), t.getId(), update(3, null, "99", null, null, null)).amount())
                .isEqualByComparingTo("99");
    }

    @Test
    void aRacedWriteSurfacesAsConflict() {
        Transaction t = row(user, 0);
        when(repository.saveAndFlush(t)).thenThrow(new ObjectOptimisticLockingFailureException(Transaction.class, t.getId()));
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(0, null, "99", null, null, null)))
                .isInstanceOf(ConflictException.class);
    }

    @Test
    void updateRejectsEmptyPatchesAndATypeChangeButAcceptsTheSameType() {
        Transaction t = row(user, 0);
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(0, null, null, null, null, null)))
                .isInstanceOf(BadRequestException.class).hasMessage("Provide a field to update");
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(0, "INCOME", null, null, null, null)))
                .isInstanceOf(BadRequestException.class).hasMessageContaining("cannot be changed");
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(0, "nonsense", "5", null, null, null)))
                .isInstanceOf(BadRequestException.class);
        assertThat(service.update(principal, group.getId(), t.getId(), update(0, "expense", "5", null, null, null)).amount())
                .isEqualByComparingTo("5");
    }

    @Test
    void updateAppliesOnlyGivenFieldsAndABlankDescriptionClears() {
        Transaction t = row(user, 0);
        t.setDescription("old");
        service.update(principal, group.getId(), t.getId(), update(0, null, "20.5", null, null, null));
        assertThat(t.getDescription()).isEqualTo("old");
        assertThat(t.getAmount()).hasToString("20.50");
        assertThat(t.getCategory()).isSameAs(groceries);
        assertThat(t.getTxnDate()).isEqualTo(LocalDate.of(2026, 11, 10));
        service.update(principal, group.getId(), t.getId(), update(0, null, null, null, null, "  new  "));
        assertThat(t.getDescription()).isEqualTo("new");
        service.update(principal, group.getId(), t.getId(), update(0, null, null, null, null, "   "));
        assertThat(t.getDescription()).isNull();
    }

    @Test
    void updateValidatesEachChangedField() {
        Transaction t = row(user, 0);
        for (UpdateTransactionRequest bad : List.of(
                update(0, null, "0", null, null, null),
                update(0, null, "1.001", null, null, null),
                update(0, null, null, null, LocalDate.of(1999, 1, 1), null),
                update(0, null, null, null, LocalDate.of(2027, 12, 1), null),
                update(0, null, null, null, null, "a".repeat(501)),
                update(0, null, null, salary.getId(), null, null))) {
            assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), bad)).isInstanceOf(BadRequestException.class);
        }
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(0, null, null, UUID.randomUUID(), null, null)))
                .isInstanceOf(ResourceNotFoundException.class);
        verify(repository, never()).saveAndFlush(any());
    }

    @Test
    void theCurrentCategoryStaysEvenWhenArchivedOrHiddenButMovingIntoOneIsRefused() {
        Transaction t = row(user, 0);
        groceries.setArchivedAt(java.time.OffsetDateTime.now());
        assertThat(service.update(principal, group.getId(), t.getId(), update(0, null, "7", groceries.getId(), null, null)).amount())
                .isEqualByComparingTo("7");
        Category fuel = category("Fuel", TransactionType.EXPENSE, null);
        hide(fuel);
        assertThatThrownBy(() -> service.update(principal, group.getId(), t.getId(), update(1, null, null, fuel.getId(), null, null)))
                .isInstanceOf(ConflictException.class);
        settings.clear();
        t.setVersion(1L);
        service.update(principal, group.getId(), t.getId(), update(1, null, null, fuel.getId(), null, null));
        assertThat(t.getCategory()).isSameAs(fuel);
    }

    @Test
    void thePlanLinkFollowsTheMonthOnlyWhenTheDateMoves() {
        Plan dec = new Plan();
        dec.setId(UUID.randomUUID());
        when(planRepository.findActiveByMonth(group.getId(), LocalDate.of(2026, 12, 1))).thenReturn(Optional.of(dec));
        Transaction t = row(user, 0);
        service.update(principal, group.getId(), t.getId(), update(0, null, "5", null, null, null));
        verifyNoInteractions(planRepository);
        service.update(principal, group.getId(), t.getId(), update(0, null, null, null, LocalDate.of(2026, 11, 10), null)); // same date
        verifyNoInteractions(planRepository);
        service.update(principal, group.getId(), t.getId(), update(0, null, null, null, LocalDate.of(2026, 12, 3), null));
        assertThat(t.getPlan()).isSameAs(dec);
        service.update(principal, group.getId(), t.getId(), update(0, null, null, null, LocalDate.of(2027, 1, 3), null));
        assertThat(t.getPlan()).isNull();
    }

    @Test
    void anIncomeStaysUnlinkedWhenItsDateMoves() {
        Transaction t = row(user, 0);
        t.setType(TransactionType.INCOME);
        t.setCategory(salary);
        service.update(principal, group.getId(), t.getId(), update(0, null, null, null, LocalDate.of(2026, 12, 3), null));
        assertThat(t.getPlan()).isNull();
        verifyNoInteractions(planRepository);
    }

    // ---- delete ---------------------------------------------------------------------------------------------------

    @Test
    void deleteMarksTheRowWithTimeAndActorInsteadOfRemovingIt() {
        Transaction t = row(user, 0);
        service.delete(principal, group.getId(), t.getId());
        assertThat(t.isDeleted()).isTrue();
        assertThat(t.getDeletedAt().toInstant()).isEqualTo(Instant.parse("2026-11-30T10:00:00Z"));
        assertThat(t.getDeletedBy()).isEqualTo(user.getId());
        verify(repository).saveAndFlush(t);
    }

    // ---- list -----------------------------------------------------------------------------------------------------

    private TransactionListQuery query(String type, UUID categoryId, LocalDate from, LocalDate to, String q, Integer page,
            Integer size) {
        return new TransactionListQuery(type, categoryId, from, to, q, null, null, null, page, size);
    }

    @Test
    void listValidatesParametersAfterTheMembershipCheck() {
        UUID gid = group.getId();
        for (TransactionListQuery bad : List.of(query("X", null, null, null, null, null, null),
                query(null, null, LocalDate.of(2026, 12, 1), LocalDate.of(2026, 11, 1), null, null, null),
                query(null, null, null, null, null, -1, null), query(null, null, null, null, null, null, 0),
                query(null, null, null, null, null, null, 101), query(null, null, null, null, "a\nb", null, null),
                new TransactionListQuery(null, null, null, null, null, BigDecimal.TEN, BigDecimal.ONE, null, null, null))) {
            assertThatThrownBy(() -> service.list(principal, gid, bad)).isInstanceOf(BadRequestException.class);
        }
        assertThatThrownBy(() -> service.list(principal, gid, query(null, UUID.randomUUID(), null, null, null, null, null)))
                .isInstanceOf(ResourceNotFoundException.class);
        verifyNoInteractions(queries);
    }

    @Test
    void listBuildsOneFilterIncludingChildCategoriesAndReturnsWholeSetTotals() {
        Category milk = category("Milk", TransactionType.EXPENSE, groceries);
        category("Fuel", TransactionType.EXPENSE, null);
        Transaction a = row(user, 0);
        a.setTxnDate(LocalDate.of(2026, 11, 12));
        Transaction b = row(other, 0);
        b.setTxnDate(LocalDate.of(2026, 11, 10));
        when(queries.totals(any(Filter.class))).thenReturn(List.of(
                new TypeTotal(TransactionType.EXPENSE, 7, new BigDecimal("70.5")),
                new TypeTotal(TransactionType.INCOME, 2, new BigDecimal("100"))));
        when(queries.page(any(Filter.class), eq(1), eq(2))).thenReturn(List.of(a, b));
        when(queries.dayTotals(any(Filter.class), eq(LocalDate.of(2026, 11, 10)), eq(LocalDate.of(2026, 11, 12)))).thenReturn(List.of(
                new DayTypeTotal(LocalDate.of(2026, 11, 10), TransactionType.EXPENSE, new BigDecimal("30")),
                new DayTypeTotal(LocalDate.of(2026, 11, 12), TransactionType.INCOME, new BigDecimal("100")),
                new DayTypeTotal(LocalDate.of(2026, 11, 12), TransactionType.EXPENSE, new BigDecimal("1.5"))));

        TransactionPageResponse r = service.list(principal, group.getId(),
                new TransactionListQuery("expense", groceries.getId(), LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 30),
                        "50%", new BigDecimal("1"), new BigDecimal("999"), other.getId(), 1, 2));

        ArgumentCaptor<Filter> f = ArgumentCaptor.forClass(Filter.class);
        verify(queries).page(f.capture(), eq(1), eq(2));
        assertThat(f.getValue().groupId()).isEqualTo(group.getId());
        assertThat(f.getValue().type()).isEqualTo(TransactionType.EXPENSE);
        assertThat(f.getValue().categoryIds()).containsExactlyInAnyOrder(groceries.getId(), milk.getId());
        assertThat(f.getValue().from()).isEqualTo(LocalDate.of(2026, 11, 1));
        assertThat(f.getValue().to()).isEqualTo(LocalDate.of(2026, 11, 30));
        assertThat(f.getValue().likePattern()).isEqualTo("%50!%%");
        assertThat(f.getValue().minAmount()).isEqualByComparingTo("1");
        assertThat(f.getValue().maxAmount()).isEqualByComparingTo("999");
        assertThat(f.getValue().createdBy()).isEqualTo(other.getId());

        assertThat(r.totalCount()).isEqualTo(9);
        assertThat(r.totalPages()).isEqualTo(5);
        assertThat(r.hasNext()).isTrue();
        assertThat(r.page()).isEqualTo(1);
        assertThat(r.size()).isEqualTo(2);
        assertThat(r.items()).hasSize(2);
        assertThat(r.totals().expense()).isEqualByComparingTo("70.50");
        assertThat(r.totals().income()).isEqualByComparingTo("100.00");
        assertThat(r.totals().net()).isEqualByComparingTo("29.50");
        assertThat(r.dayTotals()).hasSize(2);
        assertThat(r.dayTotals().get(0).date()).isEqualTo(LocalDate.of(2026, 11, 12)); // newest first
        assertThat(r.dayTotals().get(0).net()).isEqualByComparingTo("98.50");
        assertThat(r.dayTotals().get(1).net()).isEqualByComparingTo("-30.00");
        assertThat(r.items().get(0).canModify()).isTrue();   // own row (editor)
        assertThat(r.items().get(1).canModify()).isFalse();  // someone else's row
    }

    @Test
    void listWithoutResultsOrBeyondTheLastPageSkipsThePageQuery() {
        when(queries.totals(any(Filter.class))).thenReturn(List.of());
        TransactionPageResponse empty = service.list(principal, group.getId(), query(null, null, null, null, null, null, null));
        assertThat(empty.items()).isEmpty();
        assertThat(empty.totalCount()).isZero();
        assertThat(empty.totalPages()).isZero();
        assertThat(empty.hasNext()).isFalse();
        assertThat(empty.totals().net()).isEqualByComparingTo("0");
        assertThat(empty.dayTotals()).isEmpty();
        assertThat(empty.size()).isEqualTo(20);

        when(queries.totals(any(Filter.class))).thenReturn(List.of(new TypeTotal(TransactionType.EXPENSE, 3, BigDecimal.TEN)));
        TransactionPageResponse beyond = service.list(principal, group.getId(), query(null, null, null, null, null, 5, 2));
        assertThat(beyond.items()).isEmpty();
        assertThat(beyond.totalCount()).isEqualTo(3);
        assertThat(beyond.hasNext()).isFalse();
        verify(queries, never()).page(any(), anyInt(), anyInt());
        verify(queries, never()).dayTotals(any(), any(), any());
    }

    @Test
    void getReturnsTheRowWithTheCallersPermission() {
        Transaction t = row(other, 4);
        TransactionResponse r = service.get(principal, group.getId(), t.getId());
        assertThat(r.version()).isEqualTo(4);
        assertThat(r.canModify()).isFalse();
        as(MemberRole.ADMIN);
        assertThat(service.get(principal, group.getId(), t.getId()).canModify()).isTrue();
        as(MemberRole.VIEWER);
        assertThat(service.get(principal, group.getId(), t.getId()).canModify()).isFalse();
    }

    // ---- summary --------------------------------------------------------------------------------------------------

    @Test
    void summarySortsExpenseFirstLargestFirstAndSumsByType() {
        Category fuel = category("Fuel", TransactionType.EXPENSE, null);
        LocalDate from = LocalDate.of(2026, 11, 1);
        LocalDate to = LocalDate.of(2026, 11, 30);
        when(queries.byCategory(any(Filter.class))).thenReturn(List.of(
                new CategoryTypeTotal(TransactionType.INCOME, salary.getId(), 1, new BigDecimal("5000")),
                new CategoryTypeTotal(TransactionType.EXPENSE, groceries.getId(), 2, new BigDecimal("150.5")),
                new CategoryTypeTotal(TransactionType.EXPENSE, fuel.getId(), 1, new BigDecimal("400")),
                new CategoryTypeTotal(TransactionType.EXPENSE, null, 1, new BigDecimal("1"))));
        TransactionSummaryResponse s = service.summary(principal, group.getId(), from, to);
        assertThat(s.totals().expense()).isEqualByComparingTo("551.50");
        assertThat(s.totals().income()).isEqualByComparingTo("5000");
        assertThat(s.totals().net()).isEqualByComparingTo("4448.50");
        assertThat(s.totals().count()).isEqualTo(5);
        assertThat(s.categories()).extracting(c -> c.categoryName()).containsExactly("Fuel", "Groceries", "Uncategorised", "Salary");
        ArgumentCaptor<Filter> f = ArgumentCaptor.forClass(Filter.class);
        verify(queries).byCategory(f.capture());
        assertThat(f.getValue().from()).isEqualTo(from);
        assertThat(f.getValue().to()).isEqualTo(to);
        assertThat(f.getValue().groupId()).isEqualTo(group.getId());
    }

    @Test
    void summaryNeedsAValidRange() {
        LocalDate d = LocalDate.of(2026, 11, 1);
        assertThatThrownBy(() -> service.summary(principal, group.getId(), null, d)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.summary(principal, group.getId(), d, null)).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.summary(principal, group.getId(), d.plusDays(1), d)).isInstanceOf(BadRequestException.class);
        verifyNoInteractions(queries);
    }
}
