package com.spenticals.splits.service;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.splits.dto.SettlementRequest;
import com.spenticals.splits.dto.SplitOverview;
import com.spenticals.splits.dto.SplitRequest;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.sql.Date;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/** Shared expenses of a group: who paid, whose share is what, and what was handed over since. */
@Service
public class SplitService {

    private static final BigDecimal MAX_AMOUNT = new BigDecimal("1000000000.00");

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final JdbcTemplate jdbc;

    public SplitService(CurrentUserService currentUserService, GroupAccessService accessService, JdbcTemplate jdbc) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.jdbc = jdbc;
    }

    // One snapshot, so the balances always match the lists beside them.
    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public SplitOverview overview(Principal principal, UUID groupId) {
        GroupAccess access = accessService.requireMember(groupId, principal);
        requireShared(access);
        UUID me = access.user().getId();
        boolean admin = access.role() == MemberRole.ADMIN;
        boolean writer = access.role().isAtLeast(MemberRole.EDITOR);

        Set<UUID> members = members(groupId);
        Map<UUID, String> names = new HashMap<>();
        jdbc.query("select u.id, u.full_name from users u where u.id in ("
                + "select user_id from group_members where group_id = ? "
                + "union select paid_by from expense_split where group_id = ? "
                + "union select s.user_id from expense_split_share s join expense_split e on e.id = s.split_id "
                + "  where e.group_id = ? "
                + "union select from_user from settlement where group_id = ? "
                + "union select to_user from settlement where group_id = ?)",
                rs -> {
                    names.put(rs.getObject("id", UUID.class), rs.getString("full_name"));
                }, groupId, groupId, groupId, groupId, groupId);

        Map<UUID, Long> net = new HashMap<>();
        members.forEach(id -> net.put(id, 0L));

        Map<UUID, List<SplitOverview.Share>> shares = new LinkedHashMap<>();
        jdbc.query("select s.split_id, s.user_id, s.amount from expense_split_share s "
                + "join expense_split e on e.id = s.split_id where e.group_id = ? and e.deleted_at is null "
                + "order by s.user_id",
                rs -> {
                    UUID user = rs.getObject("user_id", UUID.class);
                    BigDecimal amount = rs.getBigDecimal("amount");
                    shares.computeIfAbsent(rs.getObject("split_id", UUID.class), k -> new ArrayList<>())
                            .add(new SplitOverview.Share(user, names.get(user), amount));
                    net.merge(user, -SplitMath.paise(amount), Long::sum);
                }, groupId);

        List<SplitOverview.Split> splits = jdbc.query("select id, created_by, paid_by, description, amount, "
                + "split_date, mode from expense_split where group_id = ? and deleted_at is null "
                + "order by split_date desc, created_at desc, id",
                (rs, i) -> {
                    UUID id = rs.getObject("id", UUID.class);
                    UUID payer = rs.getObject("paid_by", UUID.class);
                    BigDecimal amount = rs.getBigDecimal("amount");
                    net.merge(payer, SplitMath.paise(amount), Long::sum);
                    boolean mine = me.equals(rs.getObject("created_by", UUID.class));
                    return new SplitOverview.Split(id, rs.getString("description"), amount,
                            rs.getObject("split_date", LocalDate.class), rs.getString("mode"),
                            new SplitOverview.Person(payer, names.get(payer)),
                            shares.getOrDefault(id, List.of()), writer && (admin || mine));
                }, groupId);

        List<SplitOverview.Settlement> settlements = jdbc.query("select id, created_by, from_user, to_user, amount, "
                + "paid_on from settlement where group_id = ? and deleted_at is null "
                + "order by paid_on desc, created_at desc, id",
                (rs, i) -> {
                    UUID from = rs.getObject("from_user", UUID.class);
                    UUID to = rs.getObject("to_user", UUID.class);
                    BigDecimal amount = rs.getBigDecimal("amount");
                    net.merge(from, SplitMath.paise(amount), Long::sum);
                    net.merge(to, -SplitMath.paise(amount), Long::sum);
                    boolean mine = me.equals(rs.getObject("created_by", UUID.class));
                    return new SplitOverview.Settlement(rs.getObject("id", UUID.class),
                            new SplitOverview.Person(from, names.get(from)),
                            new SplitOverview.Person(to, names.get(to)), amount,
                            rs.getObject("paid_on", LocalDate.class), writer && (admin || mine));
                }, groupId);

        List<SplitOverview.Balance> balances = net.entrySet().stream()
                .filter(e -> e.getValue() != 0 || members.contains(e.getKey()))
                .map(e -> new SplitOverview.Balance(e.getKey(), names.get(e.getKey()), SplitMath.rupees(e.getValue()),
                        members.contains(e.getKey())))
                .sorted(java.util.Comparator.comparing(SplitOverview.Balance::net).reversed()
                        .thenComparing(SplitOverview.Balance::userId))
                .toList();
        List<SplitOverview.Transfer> transfers = SplitMath.transfers(net).stream()
                .map(t -> new SplitOverview.Transfer(new SplitOverview.Person(t.from(), names.get(t.from())),
                        new SplitOverview.Person(t.to(), names.get(t.to())), SplitMath.rupees(t.paise())))
                .toList();
        return new SplitOverview(splits, settlements, balances, transfers);
    }

    @Transactional
    public void addSplit(Principal principal, UUID groupId, SplitRequest r) {
        GroupAccess access = write(principal, groupId);
        String description = r.description().trim();
        if (description.isEmpty() || description.codePointCount(0, description.length()) > 200) {
            throw new BadRequestException("description must be 1 to 200 characters");
        }
        long total = amount(r.amount());
        requireDate(r.date());
        List<UUID> people = r.shares().stream().map(SplitRequest.Share::userId).toList();
        if (new HashSet<>(people).size() != people.size()) {
            throw new BadRequestException("A person is listed twice");
        }
        requireMembers(groupId, people);
        requireMembers(groupId, List.of(r.paidBy()));
        List<BigDecimal> values = new ArrayList<>();
        r.shares().forEach(s -> values.add(s.value()));
        String mode = r.mode().trim().toUpperCase(Locale.ROOT);
        long[] parts = switch (mode) {
            case "EQUAL" -> SplitMath.equal(total, people.size());
            case "EXACT" -> SplitMath.exact(total, values);
            case "PERCENT" -> SplitMath.percent(total, values);
            default -> throw new BadRequestException("mode must be EQUAL, EXACT or PERCENT");
        };
        UUID id = UUID.randomUUID();
        jdbc.update("insert into expense_split (id, group_id, created_by, paid_by, description, amount, split_date, "
                + "mode) values (?, ?, ?, ?, ?, ?, ?, ?)",
                id, groupId, access.user().getId(), r.paidBy(), description, SplitMath.rupees(total),
                Date.valueOf(r.date()), mode);
        for (int i = 0; i < parts.length; i++) {
            jdbc.update("insert into expense_split_share (split_id, user_id, amount) values (?, ?, ?)",
                    id, people.get(i), SplitMath.rupees(parts[i]));
        }
    }

    @Transactional
    public void addSettlement(Principal principal, UUID groupId, SettlementRequest r) {
        GroupAccess access = write(principal, groupId);
        long total = amount(r.amount());
        requireDate(r.date());
        if (r.fromUser().equals(r.toUser())) {
            throw new BadRequestException("Choose two different people");
        }
        // Someone who left can still be paid back, as long as they have a history here.
        for (UUID person : List.of(r.fromUser(), r.toUser())) {
            if (!members(groupId).contains(person) && !hasHistory(groupId, person)) {
                throw new ResourceNotFoundException("Member not found");
            }
        }
        jdbc.update("insert into settlement (id, group_id, created_by, from_user, to_user, amount, paid_on) "
                + "values (?, ?, ?, ?, ?, ?, ?)",
                UUID.randomUUID(), groupId, access.user().getId(), r.fromUser(), r.toUser(), SplitMath.rupees(total),
                Date.valueOf(r.date()));
    }

    @Transactional
    public void deleteSplit(Principal principal, UUID groupId, UUID splitId) {
        delete(principal, groupId, splitId, "expense_split", "Split not found");
    }

    @Transactional
    public void deleteSettlement(Principal principal, UUID groupId, UUID settlementId) {
        delete(principal, groupId, settlementId, "settlement", "Payment not found");
    }

    private void delete(Principal principal, UUID groupId, UUID id, String table, String missing) {
        GroupAccess access = write(principal, groupId);
        List<UUID> owners = jdbc.queryForList(
                "select created_by from " + table + " where id = ? and group_id = ? and deleted_at is null",
                UUID.class, id, groupId);
        if (owners.isEmpty()) {
            throw new ResourceNotFoundException(missing);
        }
        if (access.role() != MemberRole.ADMIN && !access.user().getId().equals(owners.get(0))) {
            throw new ForbiddenException("Only an admin or the person who added it can delete this");
        }
        jdbc.update("update " + table + " set deleted_at = now() where id = ?", id);
    }

    private GroupAccess write(Principal principal, UUID groupId) {
        GroupAccess access = accessService.requireRoleForUpdate(groupId,
                currentUserService.requireActiveUser(principal), MemberRole.EDITOR);
        requireShared(access);
        return access;
    }

    private static void requireShared(GroupAccess access) {
        if (access.group().getType() == GroupType.PERSONAL) {
            throw new BadRequestException("Splits need a shared group");
        }
    }

    private static long amount(BigDecimal value) {
        if (value == null || value.signum() <= 0 || value.compareTo(MAX_AMOUNT) > 0) {
            throw new BadRequestException("amount must be more than 0");
        }
        return SplitMath.paise(value);
    }

    private static void requireDate(LocalDate date) {
        if (date.getYear() < 2000 || date.getYear() > 2100) {
            throw new BadRequestException("date is out of range");
        }
    }

    private Set<UUID> members(UUID groupId) {
        return new HashSet<>(
                jdbc.queryForList("select user_id from group_members where group_id = ?", UUID.class, groupId));
    }

    private void requireMembers(UUID groupId, List<UUID> people) {
        if (!members(groupId).containsAll(people)) {
            throw new ResourceNotFoundException("Member not found");
        }
    }

    private boolean hasHistory(UUID groupId, UUID userId) {
        Boolean found = jdbc.queryForObject("select exists(select 1 from expense_split e "
                + "left join expense_split_share s on s.split_id = e.id "
                + "where e.group_id = ? and e.deleted_at is null and (e.paid_by = ? or s.user_id = ?))",
                Boolean.class, groupId, userId, userId);
        return Boolean.TRUE.equals(found);
    }
}
