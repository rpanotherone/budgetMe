package com.spenticals.loans.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.loans.dto.LoanRequest;
import com.spenticals.loans.dto.LoanResponse;
import com.spenticals.loans.dto.PaymentRequest;
import com.spenticals.transactions.validator.TransactionValidator;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.sql.Date;
import java.time.Clock;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Money borrowed or lent, and its repayments. The balance is the amount minus what was repaid; the interest rate is
 * recorded for reference and not accrued (the app does not claim to know a lender's schedule).
 */
@Service
public class LoanService {

    private static final String NOT_FOUND = "Loan not found";
    private static final BigDecimal MAX_AMOUNT = new BigDecimal("1000000000.00");
    private static final int MAX_PAYMENTS = 1000;

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final TransactionValidator validator;
    private final JdbcTemplate jdbc;
    private final Clock clock;

    public LoanService(CurrentUserService currentUserService, GroupAccessService accessService,
            TransactionValidator validator, JdbcTemplate jdbc, Clock clock) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.validator = validator;
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<LoanResponse> list(Principal principal, UUID groupId) {
        accessService.requireMember(groupId, principal);
        return load("l.group_id = ?", groupId);
    }

    @Transactional
    public LoanResponse create(Principal principal, UUID groupId, LoanRequest request) {
        GroupAccess access = write(principal, groupId);
        UUID id = UUID.randomUUID();
        insert(id, groupId, access.user().getId(), request);
        return one(id);
    }

    /** Used by create and by the upload of an offline profile (which keeps its own ids). */
    public void insert(UUID id, UUID groupId, UUID userId, LoanRequest r) {
        String direction = r.direction().trim().toUpperCase(Locale.ROOT);
        if (!direction.equals("LENT") && !direction.equals("BORROWED")) {
            throw new BadRequestException("direction must be LENT or BORROWED");
        }
        String name = r.name().trim();
        if (name.isEmpty() || name.codePointCount(0, name.length()) > 100) {
            throw new BadRequestException("name must be 1 to 100 characters");
        }
        BigDecimal principal = amount(r.principal(), "principal");
        BigDecimal emi = r.emi() == null ? null : amount(r.emi(), "emi");
        BigDecimal rate = r.interestRate();
        if (rate != null && (rate.signum() < 0 || rate.compareTo(new BigDecimal("100")) > 0)) {
            throw new BadRequestException("interestRate must be between 0 and 100");
        }
        if (r.startDate().isBefore(LocalDate.of(1990, 1, 1)) || r.startDate().isAfter(LocalDate.now(clock).plusYears(1))) {
            throw new BadRequestException("startDate is out of range");
        }
        if (r.dueDate() != null && r.dueDate().isBefore(r.startDate())) {
            throw new BadRequestException("dueDate must not be before startDate");
        }
        jdbc.update("insert into loans (id, group_id, user_id, direction, counterparty_name, principal_amount, "
                        + "interest_rate_pct, emi_amount, start_date, due_date, note) "
                        + "values (?, ?, ?, ?::loan_direction, ?, ?, ?, ?, ?, ?, ?) "
                        + "on conflict (id) do update set counterparty_name = excluded.counterparty_name, "
                        + "principal_amount = excluded.principal_amount, interest_rate_pct = excluded.interest_rate_pct, "
                        + "emi_amount = excluded.emi_amount, due_date = excluded.due_date, note = excluded.note",
                id, groupId, userId, direction, name, principal, rate, emi, Date.valueOf(r.startDate()),
                r.dueDate() == null ? null : Date.valueOf(r.dueDate()), validator.normalizeDescription(r.note()));
    }

    @Transactional
    public void delete(Principal principal, UUID groupId, UUID loanId) {
        GroupAccess access = write(principal, groupId);
        requireMayChange(access, groupId, loanId);
        jdbc.update("update loans set deleted_at = now() where id = ?", loanId);
    }

    @Transactional
    public LoanResponse addPayment(Principal principal, UUID groupId, UUID loanId, PaymentRequest request) {
        GroupAccess access = write(principal, groupId);
        requireMayChange(access, groupId, loanId);
        LoanResponse loan = one(loanId);
        if (loan.payments().size() >= MAX_PAYMENTS) {
            throw new BadRequestException("This loan has too many repayments");
        }
        if (amount(request.amount(), "amount").compareTo(loan.outstanding()) > 0) {
            throw new BadRequestException("A repayment cannot be more than what is still owed");
        }
        insertPayment(UUID.randomUUID(), loanId, request);
        return one(loanId);
    }

    public void insertPayment(UUID id, UUID loanId, PaymentRequest r) {
        LocalDate date = validator.validateDate(r.paidOn(), LocalDate.now(clock).plusDays(1));
        jdbc.update("insert into loan_payment (id, loan_id, amount, paid_on, note) values (?, ?, ?, ?, ?) "
                        + "on conflict (id) do update set amount = excluded.amount, paid_on = excluded.paid_on, "
                        + "note = excluded.note",
                id, loanId, amount(r.amount(), "amount"), Date.valueOf(date),
                validator.normalizeDescription(r.note()));
    }

    @Transactional
    public LoanResponse deletePayment(Principal principal, UUID groupId, UUID loanId, UUID paymentId) {
        GroupAccess access = write(principal, groupId);
        requireMayChange(access, groupId, loanId);
        if (jdbc.update("delete from loan_payment where id = ? and loan_id = ?", paymentId, loanId) == 0) {
            throw new ResourceNotFoundException("Repayment not found");
        }
        return one(loanId);
    }

    // ---- helpers ---------------------------------------------------------------------------------------------

    private GroupAccess write(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }

    /** The loan exists in this group; an editor changes their own, an admin any. */
    private void requireMayChange(GroupAccess access, UUID groupId, UUID loanId) {
        List<UUID> owners = jdbc.queryForList("select user_id from loans where id = ? and group_id = ? "
                + "and deleted_at is null", UUID.class, loanId, groupId);
        if (owners.isEmpty()) {
            throw new ResourceNotFoundException(NOT_FOUND);
        }
        if (access.role() != MemberRole.ADMIN && !access.user().getId().equals(owners.get(0))) {
            throw new ForbiddenException("Only an admin or the person who added it can change this");
        }
    }

    private static BigDecimal amount(BigDecimal value, String field) {
        if (value == null || value.signum() <= 0 || value.scale() > 2 && value.stripTrailingZeros().scale() > 2
                || value.compareTo(MAX_AMOUNT) > 0) {
            throw new BadRequestException(field + " must be more than 0 with at most 2 decimals");
        }
        return value;
    }

    private LoanResponse one(UUID id) {
        return load("l.id = ?", id).stream().findFirst()
                .orElseThrow(() -> new ResourceNotFoundException(NOT_FOUND));
    }

    private List<LoanResponse> load(String where, UUID arg) {
        Map<UUID, List<LoanResponse.Payment>> payments = new LinkedHashMap<>();
        jdbc.query("select p.id, p.loan_id, p.amount, p.paid_on, p.note from loan_payment p "
                + "join loans l on l.id = p.loan_id where l.deleted_at is null and " + where
                + " order by p.paid_on, p.created_at, p.id", rs -> {
                    payments.computeIfAbsent(rs.getObject("loan_id", UUID.class), k -> new ArrayList<>())
                            .add(new LoanResponse.Payment(rs.getObject("id", UUID.class), rs.getBigDecimal("amount"),
                                    rs.getDate("paid_on").toLocalDate(), rs.getString("note")));
                }, arg);
        return jdbc.query("select l.id, l.direction::text as direction, l.counterparty_name, l.principal_amount, "
                + "l.interest_rate_pct, l.emi_amount, l.start_date, l.due_date, l.note from loans l "
                + "where l.deleted_at is null and " + where + " order by l.start_date, l.id", (rs, i) -> {
                    UUID id = rs.getObject("id", UUID.class);
                    List<LoanResponse.Payment> own = payments.getOrDefault(id, List.of());
                    BigDecimal paid = own.stream().map(LoanResponse.Payment::amount)
                            .reduce(BigDecimal.ZERO, BigDecimal::add);
                    BigDecimal principal = rs.getBigDecimal("principal_amount");
                    return new LoanResponse(id, rs.getString("direction"), rs.getString("counterparty_name"),
                            principal, rs.getBigDecimal("interest_rate_pct"), rs.getBigDecimal("emi_amount"),
                            rs.getDate("start_date").toLocalDate(),
                            rs.getDate("due_date") == null ? null : rs.getDate("due_date").toLocalDate(),
                            rs.getString("note"), paid, principal.subtract(paid).max(BigDecimal.ZERO), own);
                }, arg);
    }
}
