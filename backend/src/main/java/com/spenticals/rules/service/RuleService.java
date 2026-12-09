package com.spenticals.rules.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.rules.dto.RuleRequest;
import com.spenticals.rules.dto.RuleResponse;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.security.Principal;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Rules are stored here; the app applies them (suggesting a category while typing, alerting on large spends). */
@Service
public class RuleService {

    private static final int MAX_RULES = 200;
    private static final BigDecimal MAX_AMOUNT = new BigDecimal("1000000000.00");

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final JdbcTemplate jdbc;

    public RuleService(CurrentUserService currentUserService, GroupAccessService accessService, JdbcTemplate jdbc) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public List<RuleResponse> list(Principal principal, UUID groupId) {
        accessService.requireMember(groupId, principal);
        return jdbc.query("select r.id, r.kind, r.keyword, r.category_id, c.name, c.type::text as category_type, "
                + "r.amount from spending_rule r left join categories c on c.id = r.category_id "
                + "where r.group_id = ? order by r.created_at, r.id",
                (rs, i) -> new RuleResponse(rs.getObject("id", UUID.class), rs.getString("kind"),
                        rs.getString("keyword"), rs.getObject("category_id", UUID.class), rs.getString("name"),
                        rs.getString("category_type"), rs.getBigDecimal("amount")),
                groupId);
    }

    @Transactional
    public void create(Principal principal, UUID groupId, RuleRequest request) {
        GroupAccess access = write(principal, groupId);
        Long count = jdbc.queryForObject("select count(*) from spending_rule where group_id = ?", Long.class, groupId);
        if (count != null && count >= MAX_RULES) {
            throw new BadRequestException("This group has too many rules");
        }
        insert(UUID.randomUUID(), groupId, access.user().getId(), request);
    }

    /** Used by create and by the upload of an offline profile (which keeps its own ids). */
    public void insert(UUID id, UUID groupId, UUID userId, RuleRequest r) {
        String kind = r.kind().trim().toUpperCase(Locale.ROOT);
        String keyword = null;
        UUID categoryId = null;
        BigDecimal amount = null;
        switch (kind) {
            case "KEYWORD" -> {
                keyword = r.keyword() == null ? "" : r.keyword().trim();
                if (keyword.isEmpty() || keyword.codePointCount(0, keyword.length()) > 100) {
                    throw new BadRequestException("keyword must be 1 to 100 characters");
                }
                categoryId = r.categoryId();
                Long usable = categoryId == null ? 0L : jdbc.queryForObject("select count(*) from categories "
                        + "where id = ? and (group_id is null or group_id = ?)", Long.class, categoryId, groupId);
                if (usable == null || usable == 0) {
                    throw new ResourceNotFoundException("Category not found");
                }
            }
            case "LARGE" -> {
                amount = r.amount();
                if (amount == null || amount.signum() <= 0 || amount.compareTo(MAX_AMOUNT) > 0
                        || amount.stripTrailingZeros().scale() > 2) {
                    throw new BadRequestException("amount must be more than 0");
                }
            }
            default -> throw new BadRequestException("kind must be KEYWORD or LARGE");
        }
        jdbc.update("insert into spending_rule (id, group_id, user_id, kind, keyword, category_id, amount) "
                + "values (?, ?, ?, ?, ?, ?, ?) on conflict (id) do nothing",
                id, groupId, userId, kind, keyword, categoryId, amount);
    }

    @Transactional
    public void delete(Principal principal, UUID groupId, UUID ruleId) {
        GroupAccess access = write(principal, groupId);
        List<UUID> owners = jdbc.queryForList("select user_id from spending_rule where id = ? and group_id = ?",
                UUID.class, ruleId, groupId);
        if (owners.isEmpty()) {
            throw new ResourceNotFoundException("Rule not found");
        }
        if (access.role() != MemberRole.ADMIN && !access.user().getId().equals(owners.get(0))) {
            throw new ForbiddenException("Only an admin or the person who added it can delete this rule");
        }
        jdbc.update("delete from spending_rule where id = ?", ruleId);
    }

    private GroupAccess write(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }
}
