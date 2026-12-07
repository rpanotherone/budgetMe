package com.spenticals.transactions.service;

import com.spenticals.budgets.mapper.AllocationMapper;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.service.CategoryScopeLoader;
import com.spenticals.categories.service.CategoryScopeLoader.Scope;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.plans.entity.Plan;
import com.spenticals.plans.repository.PlanRepository;
import com.spenticals.transactions.dto.CategoryTotalResponse;
import com.spenticals.transactions.dto.CreateTransactionRequest;
import com.spenticals.transactions.dto.DayTotals;
import com.spenticals.transactions.dto.TransactionListQuery;
import com.spenticals.transactions.dto.TransactionPageResponse;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.dto.TransactionSummaryResponse;
import com.spenticals.transactions.dto.TransactionTotals;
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
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.Clock;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TransactionServiceImpl implements TransactionService {

    public static final String NOT_FOUND_MESSAGE = "Transaction not found";
    public static final String CATEGORY_NOT_FOUND_MESSAGE = "Category not found";
    public static final String CATEGORY_ARCHIVED_MESSAGE = "This category is archived and cannot be used for a transaction";
    public static final String CATEGORY_HIDDEN_MESSAGE = "This category is hidden and cannot be used for a transaction";
    public static final String NOT_OWNER_MESSAGE = "You can only change your own transactions";
    public static final String NOTHING_TO_UPDATE_MESSAGE = "Provide a field to update";
    public static final String TYPE_CHANGE_MESSAGE =
            "The type of a transaction cannot be changed. Delete it and add a new one";
    public static final String VERSION_MESSAGE =
            "This transaction was changed by someone else. Reload it and try again";

    private static final Logger log = LoggerFactory.getLogger(TransactionServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final TransactionRepository repository;
    private final TransactionQueries queries;
    private final PlanRepository planRepository;
    private final CategoryScopeLoader scopeLoader;
    private final TransactionValidator validator;
    private final TransactionMapper mapper;
    private final Clock clock;

    public TransactionServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            TransactionRepository repository, TransactionQueries queries, PlanRepository planRepository,
            CategoryScopeLoader scopeLoader, TransactionValidator validator, TransactionMapper mapper, Clock clock) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.repository = repository;
        this.queries = queries;
        this.planRepository = planRepository;
        this.scopeLoader = scopeLoader;
        this.validator = validator;
        this.mapper = mapper;
        this.clock = clock;
    }

    /** ADMIN/EDITOR; locks the group row so the writes of one group (and the version check) are serialised. */
    private GroupAccess writeAccess(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }

    private Transaction load(UUID groupId, UUID transactionId) {
        return repository.findInGroup(groupId, transactionId)
                .orElseThrow(() -> new ResourceNotFoundException(NOT_FOUND_MESSAGE));
    }

    private static void requireMayChange(GroupAccess access, Transaction t) {
        if (!TransactionMapper.canModify(access.role(), access.user().getId(), t)) {
            throw new ForbiddenException(NOT_OWNER_MESSAGE);
        }
    }

    private TransactionResponse respond(Transaction t, Scope scope, GroupAccess access) {
        return mapper.toResponse(t, scope, access.role(), access.user().getId());
    }

    /**
     * Same rules as budget allocations: the category must be in scope of the group (404), of the transaction's type
     * (400), not archived (409) and not hidden for the group, own flag or parent's (409).
     */
    private Category requireUsableCategory(Scope scope, UUID categoryId, TransactionType type) {
        Category c = scope.byId().get(categoryId);
        if (c == null) {
            throw new ResourceNotFoundException(CATEGORY_NOT_FOUND_MESSAGE);
        }
        if (c.getType() != type) {
            throw new BadRequestException(type == TransactionType.EXPENSE
                    ? "An expense needs an EXPENSE category" : "An income needs an INCOME category");
        }
        if (c.isArchived()) {
            throw new ConflictException(CATEGORY_ARCHIVED_MESSAGE);
        }
        if (AllocationMapper.isHidden(c, scope.settings())) {
            throw new ConflictException(CATEGORY_HIDDEN_MESSAGE);
        }
        return c;
    }

    /** EXPENSE: the group's ACTIVE plan of the month of the date, if any; INCOME: never linked. */
    private Plan planFor(UUID groupId, TransactionType type, LocalDate date) {
        if (type != TransactionType.EXPENSE) {
            return null;
        }
        return planRepository.findActiveByMonth(groupId, YearMonth.from(date).atDay(1)).orElse(null);
    }

    // ---- create ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public TransactionResponse create(Principal principal, UUID groupId, CreateTransactionRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        TransactionType type = validator.parseType(request.type());
        BigDecimal amount = validator.validateAmount(request.amount());
        LocalDate date = validator.validateDate(request.txnDate(), LocalDate.now(clock));
        String description = validator.normalizeDescription(request.description());
        Scope scope = scopeLoader.load(groupId);
        Category category = requireUsableCategory(scope, request.categoryId(), type);

        Transaction t = new Transaction();
        t.setGroup(access.group());
        t.setUser(access.user());
        t.setType(type);
        t.setAmount(amount);
        t.setTxnDate(date);
        t.setDescription(description);
        t.setCategory(category);
        t.setPlan(planFor(groupId, type, date));
        Transaction saved = repository.saveAndFlush(t);
        log.info("transaction.created groupId={} transactionId={} type={} actorId={}", groupId, saved.getId(), type,
                access.user().getId());
        return respond(saved, scope, access);
    }

    // ---- read -----------------------------------------------------------------------------------------------------

    @Override
    @Transactional(readOnly = true)
    public TransactionResponse get(Principal principal, UUID groupId, UUID transactionId) {
        GroupAccess access = accessService.requireMember(groupId, principal);
        Transaction t = load(groupId, transactionId);
        return respond(t, scopeLoader.load(groupId), access);
    }

    @Override
    @Transactional(readOnly = true)
    public TransactionPageResponse list(Principal principal, UUID groupId, TransactionListQuery query) {
        GroupAccess access = accessService.requireMember(groupId, principal);
        TransactionType type = validator.parseTypeFilter(query.type());
        validator.validateDateRange(query.from(), query.to());
        validator.validateAmountRange(query.minAmount(), query.maxAmount());
        String like = validator.likePattern(query.q());
        int page = validator.validatePage(query.page());
        int size = validator.validateSize(query.size());

        Scope scope = scopeLoader.load(groupId);
        List<UUID> categoryIds = null;
        if (query.categoryId() != null) {
            if (!scope.byId().containsKey(query.categoryId())) {
                throw new ResourceNotFoundException(CATEGORY_NOT_FOUND_MESSAGE);
            }
            categoryIds = scope.idsWithChildren(query.categoryId());
        }
        Filter filter = new Filter(groupId, type, categoryIds, query.from(), query.to(), like, query.minAmount(),
                query.maxAmount(), query.createdBy());

        TransactionTotals totals = totalsOf(queries.totals(filter));
        List<Transaction> rows = totals.count() == 0 || (long) page * size >= totals.count() ? List.of()
                : queries.page(filter, page, size);
        List<TransactionResponse> items = rows.stream().map(t -> respond(t, scope, access)).toList();

        List<DayTotals> days = List.of();
        if (!rows.isEmpty()) {
            LocalDate newest = rows.get(0).getTxnDate();
            LocalDate oldest = rows.get(rows.size() - 1).getTxnDate();
            days = dayTotals(queries.dayTotals(filter, oldest, newest));
        }
        int totalPages = (int) ((totals.count() + size - 1) / size);
        return new TransactionPageResponse(items, page, size, totals.count(), totalPages, page + 1 < totalPages, totals,
                days);
    }

    private static TransactionTotals totalsOf(List<TypeTotal> rows) {
        BigDecimal expense = BigDecimal.ZERO;
        BigDecimal income = BigDecimal.ZERO;
        long count = 0;
        for (TypeTotal r : rows) {
            count += r.count();
            if (r.type() == TransactionType.EXPENSE) {
                expense = expense.add(r.amount());
            } else {
                income = income.add(r.amount());
            }
        }
        return TransactionTotals.of(expense, income, count);
    }

    /** Newest day first, like the list. */
    private static List<DayTotals> dayTotals(List<DayTypeTotal> rows) {
        Map<LocalDate, BigDecimal[]> byDay = new TreeMap<>(Comparator.reverseOrder());
        for (DayTypeTotal r : rows) {
            BigDecimal[] sums = byDay.computeIfAbsent(r.date(), d -> new BigDecimal[] {BigDecimal.ZERO, BigDecimal.ZERO});
            int i = r.type() == TransactionType.EXPENSE ? 0 : 1;
            sums[i] = sums[i].add(r.amount());
        }
        List<DayTotals> out = new ArrayList<>();
        byDay.forEach((date, s) -> out.add(new DayTotals(date, s[0].setScale(2), s[1].setScale(2),
                s[1].subtract(s[0]).setScale(2))));
        return out;
    }

    // ---- update ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public TransactionResponse update(Principal principal, UUID groupId, UUID transactionId,
            UpdateTransactionRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        Transaction t = load(groupId, transactionId);
        requireMayChange(access, t);
        if (request.amount() == null && request.categoryId() == null && request.txnDate() == null
                && request.description() == null && request.type() == null) {
            throw new BadRequestException(NOTHING_TO_UPDATE_MESSAGE);
        }
        if (request.type() != null && validator.parseType(request.type()) != t.getType()) {
            throw new BadRequestException(TYPE_CHANGE_MESSAGE);
        }
        BigDecimal amount = request.amount() == null ? null : validator.validateAmount(request.amount());
        LocalDate date = request.txnDate() == null ? null
                : validator.validateDate(request.txnDate(), LocalDate.now(clock));
        boolean descriptionGiven = request.description() != null;
        String description = validator.normalizeDescription(request.description());
        Scope scope = scopeLoader.load(groupId);
        Category category = null;
        if (request.categoryId() != null && !isCurrentCategory(t, request.categoryId())) {
            category = requireUsableCategory(scope, request.categoryId(), t.getType());
        }
        if (!request.version().equals(t.getVersion())) {
            throw new ConflictException(VERSION_MESSAGE);
        }

        if (amount != null) {
            t.setAmount(amount);
        }
        if (category != null) {
            t.setCategory(category);
        }
        if (descriptionGiven) {
            t.setDescription(description);
        }
        if (date != null && !date.equals(t.getTxnDate())) {
            t.setTxnDate(date);
            t.setPlan(planFor(groupId, t.getType(), date)); // the plan link follows the month, only when the date moves
        }
        Transaction saved;
        try {
            saved = repository.saveAndFlush(t);
        } catch (ObjectOptimisticLockingFailureException raced) {
            throw new ConflictException(VERSION_MESSAGE);
        }
        log.info("transaction.updated groupId={} transactionId={} actorId={}", groupId, transactionId,
                access.user().getId());
        return respond(saved, scope, access);
    }

    private static boolean isCurrentCategory(Transaction t, UUID categoryId) {
        return t.getCategory() != null && t.getCategory().getId().equals(categoryId);
    }

    // ---- delete (soft) ----------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public void delete(Principal principal, UUID groupId, UUID transactionId) {
        GroupAccess access = writeAccess(principal, groupId);
        Transaction t = load(groupId, transactionId); // a second delete finds nothing: 404
        requireMayChange(access, t);
        t.setDeletedAt(OffsetDateTime.now(clock));
        t.setDeletedBy(access.user().getId());
        repository.saveAndFlush(t);
        log.info("transaction.deleted groupId={} transactionId={} actorId={}", groupId, transactionId,
                access.user().getId());
    }

    // ---- summary ----------------------------------------------------------------------------------------------------

    @Override
    @Transactional(readOnly = true)
    public TransactionSummaryResponse summary(Principal principal, UUID groupId, LocalDate from, LocalDate to) {
        accessService.requireMember(groupId, principal);
        if (from == null || to == null) {
            throw new BadRequestException("from and to are required");
        }
        validator.validateDateRange(from, to);
        Scope scope = scopeLoader.load(groupId);
        List<CategoryTypeTotal> rows = queries.byCategory(Filter.ofRange(groupId, from, to));
        BigDecimal expense = BigDecimal.ZERO;
        BigDecimal income = BigDecimal.ZERO;
        long count = 0;
        List<CategoryTotalResponse> categories = new ArrayList<>();
        for (CategoryTypeTotal r : rows) {
            count += r.count();
            if (r.type() == TransactionType.EXPENSE) {
                expense = expense.add(r.amount());
            } else {
                income = income.add(r.amount());
            }
            categories.add(mapper.toCategoryTotal(r, scope));
        }
        categories.sort(Comparator.comparing((CategoryTotalResponse c) -> c.type() != TransactionType.EXPENSE)
                .thenComparing(CategoryTotalResponse::amount, Comparator.reverseOrder())
                .thenComparing(CategoryTotalResponse::categoryName, String.CASE_INSENSITIVE_ORDER)
                .thenComparing(c -> c.categoryId() == null ? "" : c.categoryId().toString()));
        return new TransactionSummaryResponse(from, to, TransactionTotals.of(expense, income, count), categories);
    }
}
