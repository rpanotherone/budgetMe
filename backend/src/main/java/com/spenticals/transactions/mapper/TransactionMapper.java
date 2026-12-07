package com.spenticals.transactions.mapper;

import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.mapper.CategoryMapper;
import com.spenticals.categories.service.CategoryScopeLoader.Scope;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.transactions.dto.CategoryTotalResponse;
import com.spenticals.transactions.dto.CreatedByResponse;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.entity.Transaction;
import com.spenticals.transactions.repository.TransactionQueries.CategoryTypeTotal;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Entity to response. Pure functions, no database access (the category scope is loaded once per request). */
@Component
public class TransactionMapper {

    public static final String UNCATEGORISED = "Uncategorised";

    /** ADMIN may change any row, EDITOR only their own, VIEWER nothing. */
    public static boolean canModify(MemberRole role, UUID actorId, Transaction t) {
        if (role == MemberRole.ADMIN) {
            return true;
        }
        return role == MemberRole.EDITOR && t.getUser() != null && t.getUser().getId().equals(actorId);
    }

    public TransactionResponse toResponse(Transaction t, Scope scope, MemberRole role, UUID actorId) {
        Category c = t.getCategory();
        CategoryGroupSetting s = c == null ? null : scope.settings().get(c.getId());
        CreatedByResponse by = t.getUser() == null ? null
                : new CreatedByResponse(t.getUser().getId(), t.getUser().getFullName());
        return new TransactionResponse(t.getId(), t.getGroup().getId(), t.getPlan() == null ? null : t.getPlan().getId(),
                t.getType(), t.getAmount(), t.getTxnDate(), t.getDescription(),
                c == null ? null : c.getId(),
                c == null || c.getParent() == null ? null : c.getParent().getId(),
                c == null ? UNCATEGORISED : CategoryMapper.effectiveName(c, s),
                c == null ? null : CategoryMapper.effectiveIcon(c, s),
                c == null ? null : CategoryMapper.effectiveColor(c, s),
                by, canModify(role, actorId, t), t.getVersion() == null ? 0 : t.getVersion(),
                t.getCreatedAt(), t.getUpdatedAt(), t.getReceiptUrl(), t.isRecurring(), t.getRecurrenceRule());
    }

    public CategoryTotalResponse toCategoryTotal(CategoryTypeTotal row, Scope scope) {
        Category c = row.categoryId() == null ? null : scope.byId().get(row.categoryId());
        CategoryGroupSetting s = c == null ? null : scope.settings().get(c.getId());
        return new CategoryTotalResponse(row.type(), row.categoryId(),
                c == null || c.getParent() == null ? null : c.getParent().getId(),
                c == null ? UNCATEGORISED : CategoryMapper.effectiveName(c, s),
                c == null ? null : CategoryMapper.effectiveIcon(c, s),
                c == null ? null : CategoryMapper.effectiveColor(c, s),
                row.amount().setScale(2), row.count());
    }
}
