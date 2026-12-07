package com.spenticals.categories.service;

import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.repository.CategoryGroupSettingRepository;
import com.spenticals.categories.repository.CategoryRepository;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Loads what one group can see of the categories (system defaults plus its own, archived included) together with its
 * overrides, in two queries. Used by modules that must resolve effective names or check category visibility
 * (transactions). The hidden/archived rules live in {@code AllocationMapper.isHidden} and {@code Category.isArchived}.
 */
@Component
public class CategoryScopeLoader {

    /** Everything one group can see, indexed by category id. */
    public record Scope(List<Category> all, Map<UUID, Category> byId, Map<UUID, CategoryGroupSetting> settings) {

        /** The category and, when it is a parent, all its children (archived and hidden included). */
        public List<UUID> idsWithChildren(UUID categoryId) {
            return all.stream()
                    .filter(c -> c.getId().equals(categoryId)
                            || (c.getParent() != null && c.getParent().getId().equals(categoryId)))
                    .map(Category::getId).toList();
        }
    }

    private final CategoryRepository categoryRepository;
    private final CategoryGroupSettingRepository settingRepository;

    public CategoryScopeLoader(CategoryRepository categoryRepository, CategoryGroupSettingRepository settingRepository) {
        this.categoryRepository = categoryRepository;
        this.settingRepository = settingRepository;
    }

    public Scope load(UUID groupId) {
        List<Category> all = categoryRepository.findAllInScope(groupId);
        Map<UUID, Category> byId = new HashMap<>();
        for (Category c : all) {
            byId.put(c.getId(), c);
        }
        Map<UUID, CategoryGroupSetting> settings = new HashMap<>();
        for (CategoryGroupSetting s : settingRepository.findAllOfGroup(groupId)) {
            settings.put(s.getCategory().getId(), s);
        }
        return new Scope(all, byId, settings);
    }
}
