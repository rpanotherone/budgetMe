package com.spenticals.investments.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.investments.dto.InvestmentRequest;
import com.spenticals.investments.dto.InvestmentResponse;
import com.spenticals.transactions.validator.TransactionValidator;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.sql.Date;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Holdings with the amount put in and the value the person last typed in. No market prices are fetched. */
@Service
public class InvestmentService {

    private static final Set<String> TYPES = Set.of("STOCK", "MF", "FD", "REAL_ESTATE", "GOLD", "OTHER");
    private static final BigDecimal MAX = new BigDecimal("1000000000.00");
    private static final String SELECT = "select id, name, type::text as type, invested, current_value, "
            + "purchase_date, value_date, note from investments";

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final TransactionValidator validator;
    private final JdbcTemplate jdbc;
    private final Clock clock;

    public InvestmentService(CurrentUserService currentUserService, GroupAccessService accessService,
            TransactionValidator validator, JdbcTemplate jdbc, Clock clock) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.validator = validator;
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<InvestmentResponse> list(Principal principal, UUID groupId) {
        accessService.requireMember(groupId, principal);
        return jdbc.query(SELECT + " where group_id = ? and deleted_at is null order by purchase_date, id",
                (rs, i) -> row(rs), groupId);
    }

    @Transactional
    public InvestmentResponse create(Principal principal, UUID groupId, InvestmentRequest request) {
        GroupAccess access = write(principal, groupId);
        UUID id = UUID.randomUUID();
        insert(id, groupId, access.user().getId(), request);
        return one(id);
    }

    /** Used by create and by the upload of an offline profile (which keeps its own ids). */
    public void insert(UUID id, UUID groupId, UUID userId, InvestmentRequest r) {
        String type = r.type().trim().toUpperCase(Locale.ROOT);
        if (!TYPES.contains(type)) {
            throw new BadRequestException("type is not supported");
        }
        String name = r.name().trim();
        if (name.isEmpty() || name.codePointCount(0, name.length()) > 200) {
            throw new BadRequestException("name must be 1 to 200 characters");
        }
        BigDecimal invested = amount(r.invested(), "invested", false);
        BigDecimal current = r.currentValue() == null ? invested : amount(r.currentValue(), "currentValue", true);
        if (r.startDate().isBefore(LocalDate.of(1950, 1, 1)) || r.startDate().isAfter(LocalDate.now(clock).plusDays(1))) {
            throw new BadRequestException("startDate is out of range");
        }
        jdbc.update("insert into investments (id, group_id, user_id, name, type, invested, current_value, "
                        + "purchase_date, value_date, note) values (?, ?, ?, ?, ?::investment_type, ?, ?, ?, ?, ?) "
                        + "on conflict (id) do update set name = excluded.name, invested = excluded.invested, "
                        + "current_value = excluded.current_value, value_date = excluded.value_date, "
                        + "note = excluded.note",
                id, groupId, userId, name, type, invested, current, Date.valueOf(r.startDate()),
                Date.valueOf(LocalDate.now(clock)), validator.normalizeDescription(r.note()));
    }

    @Transactional
    public InvestmentResponse updateValue(Principal principal, UUID groupId, UUID id, BigDecimal value) {
        requireMayChange(write(principal, groupId), groupId, id);
        jdbc.update("update investments set current_value = ?, value_date = ? where id = ?",
                amount(value, "currentValue", true), Date.valueOf(LocalDate.now(clock)), id);
        return one(id);
    }

    @Transactional
    public void delete(Principal principal, UUID groupId, UUID id) {
        requireMayChange(write(principal, groupId), groupId, id);
        jdbc.update("update investments set deleted_at = now() where id = ?", id);
    }

    private GroupAccess write(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }

    private void requireMayChange(GroupAccess access, UUID groupId, UUID id) {
        List<UUID> owners = jdbc.queryForList("select user_id from investments where id = ? and group_id = ? "
                + "and deleted_at is null", UUID.class, id, groupId);
        if (owners.isEmpty()) {
            throw new ResourceNotFoundException("Investment not found");
        }
        if (access.role() != MemberRole.ADMIN && !access.user().getId().equals(owners.get(0))) {
            throw new ForbiddenException("Only an admin or the person who added it can change this");
        }
    }

    /** A holding can be worth nothing, but money put in must be more than 0. */
    private static BigDecimal amount(BigDecimal value, String field, boolean zeroAllowed) {
        if (value == null || value.signum() < 0 || (!zeroAllowed && value.signum() == 0)
                || value.stripTrailingZeros().scale() > 2 || value.compareTo(MAX) > 0) {
            throw new BadRequestException(field + " is not a valid amount");
        }
        return value;
    }

    private InvestmentResponse one(UUID id) {
        return jdbc.queryForObject(SELECT + " where id = ?", (rs, i) -> row(rs), id);
    }

    private static InvestmentResponse row(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new InvestmentResponse(rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("type"),
                rs.getBigDecimal("invested"), rs.getBigDecimal("current_value"),
                rs.getDate("purchase_date").toLocalDate(),
                rs.getDate("value_date") == null ? null : rs.getDate("value_date").toLocalDate(),
                rs.getString("note"));
    }
}
