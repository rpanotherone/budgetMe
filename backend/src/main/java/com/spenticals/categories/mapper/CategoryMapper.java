package com.spenticals.categories.mapper;

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CategoryTreeResponse;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.common.enums.TransactionType;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Turns categories plus one group's overrides into what that group sees ("effective" name, icon, colour) and builds
 * the two-level tree. Pure functions, no database access.
 *
 * <p>Order (documented in CATEGORIES_API.md): at every level the system defaults come first in their stable seed
 * order ({@code sortOrder}), then the group's custom categories alphabetically by effective name (case-insensitive,
 * id as tie-break).
 */
@Component
public class CategoryMapper {

    /** Category is a system default when it has no group. */
    public static boolean isSystem(Category c) {
        return c.getGroup() == null;
    }

    public static String effectiveName(Category c, CategoryGroupSetting s) {
        return isSystem(c) && s != null && s.getDisplayName() != null ? s.getDisplayName() : c.getName();
    }

    public static String effectiveIcon(Category c, CategoryGroupSetting s) {
        return isSystem(c) && s != null && s.getIcon() != null ? s.getIcon() : c.getIcon();
    }

    public static String effectiveColor(Category c, CategoryGroupSetting s) {
        return isSystem(c) && s != null && s.getColor() != null ? s.getColor() : c.getColor();
    }

    public static boolean isHidden(CategoryGroupSetting s) {
        return s != null && s.isHidden();
    }

    public static boolean isOverridden(Category c, CategoryGroupSetting s) {
        return isSystem(c) && s != null && (s.getDisplayName() != null || s.getIcon() != null || s.getColor() != null);
    }

    public CategoryResponse toResponse(Category c, CategoryGroupSetting s, int childCount, List<CategoryResponse> children) {
        boolean system = isSystem(c);
        return new CategoryResponse(c.getId(), c.getParent() == null ? null : c.getParent().getId(), c.getType(),
                effectiveName(c, s), system ? c.getName() : null, effectiveIcon(c, s), effectiveColor(c, s),
                system, isHidden(s), c.isArchived(), isOverridden(c, s), c.getSortOrder(), childCount, children);
    }

    /** Number of non-archived children (hidden ones included) of every category that has any. */
    public Map<UUID, Integer> activeChildCounts(List<Category> all) {
        Map<UUID, Integer> counts = new HashMap<>();
        for (Category c : all) {
            if (c.getParent() != null && !c.isArchived()) {
                counts.merge(c.getParent().getId(), 1, Integer::sum);
            }
        }
        return counts;
    }

    /**
     * @param all      every category in scope of the group (system + custom, archived included)
     * @param settings the group's overrides by category id
     * @param type     only this type, or null for both
     */
    public CategoryTreeResponse toTree(List<Category> all, Map<UUID, CategoryGroupSetting> settings,
            TransactionType type, boolean includeHidden, boolean includeArchived) {
        Map<UUID, Integer> childCounts = activeChildCounts(all);
        Map<UUID, List<Category>> childrenByParent = new HashMap<>();
        List<Category> parents = new ArrayList<>();
        for (Category c : all) {
            if (c.getParent() == null) {
                parents.add(c);
            } else {
                childrenByParent.computeIfAbsent(c.getParent().getId(), k -> new ArrayList<>()).add(c);
            }
        }
        Comparator<Category> order = displayOrder(settings);

        Map<String, Integer> counts = new LinkedHashMap<>();
        counts.put(TransactionType.EXPENSE.name(), 0);
        counts.put(TransactionType.INCOME.name(), 0);
        List<CategoryResponse> out = new ArrayList<>();
        parents.sort(order);
        for (Category p : parents) {
            if (!shown(p, settings.get(p.getId()), includeHidden, includeArchived)) {
                continue;
            }
            counts.merge(p.getType().name(), 1, Integer::sum);
            if (type != null && p.getType() != type) {
                continue;
            }
            List<Category> kids = new ArrayList<>(childrenByParent.getOrDefault(p.getId(), List.of()));
            kids.sort(order);
            List<CategoryResponse> kidResponses = new ArrayList<>();
            for (Category k : kids) {
                CategoryGroupSetting ks = settings.get(k.getId());
                if (shown(k, ks, includeHidden, includeArchived)) {
                    kidResponses.add(toResponse(k, ks, childCounts.getOrDefault(k.getId(), 0), null));
                }
            }
            out.add(toResponse(p, settings.get(p.getId()), childCounts.getOrDefault(p.getId(), 0), kidResponses));
        }
        return new CategoryTreeResponse(counts, out);
    }

    private static boolean shown(Category c, CategoryGroupSetting s, boolean includeHidden, boolean includeArchived) {
        return (includeHidden || !isHidden(s)) && (includeArchived || !c.isArchived());
    }

    /** System first by seed order, then custom alphabetically by effective name. */
    static Comparator<Category> displayOrder(Map<UUID, CategoryGroupSetting> settings) {
        return Comparator
                .comparing((Category c) -> !isSystem(c))
                .thenComparingInt(c -> isSystem(c) ? c.getSortOrder() : 0)
                .thenComparing(c -> effectiveName(c, settings.get(c.getId())).toLowerCase(Locale.ROOT))
                .thenComparing(Category::getId);
    }
}
