package com.spenticals.categories.mapper;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CategoryTreeResponse;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.groups.entity.Group;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class CategoryMapperTest {

    private final CategoryMapper mapper = new CategoryMapper();
    private final Group group = new Group();
    private final List<Category> all = new ArrayList<>();
    private final Map<UUID, CategoryGroupSetting> settings = new HashMap<>();

    private Category sys(String name, TransactionType type, int order, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setName(name);
        c.setType(type);
        c.setSortOrder(order);
        c.setParent(parent);
        c.setIcon("home");
        c.setColor("#10B981");
        c.setSystem(true);
        all.add(c);
        return c;
    }

    private Category own(String name, TransactionType type, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setGroup(group);
        c.setName(name);
        c.setType(type);
        c.setParent(parent);
        all.add(c);
        return c;
    }

    private CategoryGroupSetting set(Category c) {
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setCategory(c);
        settings.put(c.getId(), s);
        return s;
    }

    private static List<String> names(List<CategoryResponse> list) {
        return list.stream().map(CategoryResponse::name).toList();
    }

    @Test
    void effectiveValuesUseTheOverrideOnlyForSystemCategories() {
        Category s = sys("Groceries", TransactionType.EXPENSE, 10, null);
        CategoryGroupSetting o = set(s);
        o.setDisplayName("Food");
        o.setIcon("flight");
        o.setColor("#EF4444");
        CategoryResponse r = mapper.toResponse(s, o, 2, null);
        assertThat(r.name()).isEqualTo("Food");
        assertThat(r.defaultName()).isEqualTo("Groceries");
        assertThat(r.icon()).isEqualTo("flight");
        assertThat(r.color()).isEqualTo("#EF4444");
        assertThat(r.overridden()).isTrue();
        assertThat(r.isSystem()).isTrue();
        assertThat(r.childCount()).isEqualTo(2);

        // a (never expected) override row on a custom category is ignored
        Category c = own("Pets", TransactionType.EXPENSE, null);
        CategoryGroupSetting stray = set(c);
        stray.setDisplayName("Hacked");
        stray.setHidden(true);
        CategoryResponse cr = mapper.toResponse(c, stray, 0, null);
        assertThat(cr.name()).isEqualTo("Pets");
        assertThat(cr.defaultName()).isNull();
        assertThat(cr.overridden()).isFalse();
        assertThat(cr.hidden()).isTrue();
    }

    @Test
    void partialOverrideFallsBackToTheSharedValues() {
        Category s = sys("Groceries", TransactionType.EXPENSE, 10, null);
        CategoryGroupSetting o = set(s);
        o.setColor("#EF4444");
        CategoryResponse r = mapper.toResponse(s, o, 0, null);
        assertThat(r.name()).isEqualTo("Groceries");
        assertThat(r.icon()).isEqualTo("home");
        assertThat(r.color()).isEqualTo("#EF4444");
        assertThat(r.overridden()).isTrue();
    }

    @Test
    void treeListsSystemInSeedOrderThenCustomAlphabeticallyAndNestsChildren() {
        Category b = sys("B system", TransactionType.EXPENSE, 20, null);
        Category a = sys("A system", TransactionType.EXPENSE, 10, null);
        sys("Child 2", TransactionType.EXPENSE, 20, a);
        sys("Child 1", TransactionType.EXPENSE, 10, a);
        own("zebra", TransactionType.EXPENSE, null);
        Category apple = own("Apple", TransactionType.EXPENSE, null);
        own("mine under A", TransactionType.EXPENSE, a);
        own("Banana under A", TransactionType.EXPENSE, a);
        own("Kid of apple", TransactionType.EXPENSE, apple);
        sys("Salary", TransactionType.INCOME, 10, null);

        CategoryTreeResponse tree = mapper.toTree(all, settings, TransactionType.EXPENSE, false, false);

        assertThat(names(tree.categories())).containsExactly("A system", "B system", "Apple", "zebra");
        assertThat(names(tree.categories().get(0).children()))
                .containsExactly("Child 1", "Child 2", "Banana under A", "mine under A");
        assertThat(tree.categories().get(0).childCount()).isEqualTo(4);
        assertThat(names(tree.categories().get(2).children())).containsExactly("Kid of apple");
        assertThat(tree.categories().get(1).children()).isEmpty();
        assertThat(b.getId()).isEqualTo(tree.categories().get(1).id());
        assertThat(tree.categories().get(0).children().get(0).children()).isNull(); // children are leaves
        // counts ignore the type filter
        assertThat(tree.counts()).containsEntry("EXPENSE", 4).containsEntry("INCOME", 1);
    }

    @Test
    void customOrderUsesTheEffectiveNameCaseInsensitively() {
        own("b", TransactionType.EXPENSE, null);
        own("A", TransactionType.EXPENSE, null);
        own("C", TransactionType.EXPENSE, null);
        assertThat(names(mapper.toTree(all, settings, null, false, false).categories())).containsExactly("A", "b", "C");
    }

    @Test
    void typeFilterKeepsOnlyThatTypeAndNullKeepsBoth() {
        sys("Food", TransactionType.EXPENSE, 10, null);
        sys("Salary", TransactionType.INCOME, 10, null);
        assertThat(names(mapper.toTree(all, settings, TransactionType.INCOME, false, false).categories()))
                .containsExactly("Salary");
        assertThat(mapper.toTree(all, settings, null, false, false).categories()).hasSize(2);
    }

    @Test
    void hiddenCategoriesAreExcludedUnlessRequestedAndAHiddenParentTakesItsChildrenAlong() {
        Category p = sys("Parent", TransactionType.EXPENSE, 10, null);
        Category kid = sys("Kid", TransactionType.EXPENSE, 10, p);
        Category other = sys("Other", TransactionType.EXPENSE, 20, null);
        sys("Other kid", TransactionType.EXPENSE, 10, other);
        set(kid).setHidden(true);

        CategoryTreeResponse normal = mapper.toTree(all, settings, null, false, false);
        assertThat(normal.categories().get(0).children()).isEmpty();
        assertThat(normal.categories().get(0).childCount()).isEqualTo(1); // hidden kids still counted

        set(p).setHidden(true);
        CategoryTreeResponse parentHidden = mapper.toTree(all, settings, null, false, false);
        assertThat(names(parentHidden.categories())).containsExactly("Other");
        assertThat(parentHidden.counts()).containsEntry("EXPENSE", 1);

        CategoryTreeResponse manage = mapper.toTree(all, settings, null, true, false);
        assertThat(names(manage.categories())).containsExactly("Parent", "Other");
        assertThat(manage.categories().get(0).hidden()).isTrue();
        assertThat(manage.categories().get(0).children().get(0).hidden()).isTrue();
        assertThat(manage.counts()).containsEntry("EXPENSE", 2);
    }

    @Test
    void archivedCategoriesAreExcludedUnlessRequested() {
        Category p = own("Pets", TransactionType.EXPENSE, null);
        Category kid = own("Food", TransactionType.EXPENSE, p);
        own("Active", TransactionType.EXPENSE, null);
        kid.setArchivedAt(OffsetDateTime.now());
        assertThat(mapper.toTree(all, settings, null, false, false).categories().get(1).children()).isEmpty();
        assertThat(mapper.toTree(all, settings, null, false, false).categories().get(1).childCount()).isZero();
        assertThat(mapper.toTree(all, settings, null, false, true).categories().get(1).children()).hasSize(1);
        p.setArchivedAt(OffsetDateTime.now());
        CategoryTreeResponse t = mapper.toTree(all, settings, null, false, false);
        assertThat(names(t.categories())).containsExactly("Active");
        assertThat(t.counts()).containsEntry("EXPENSE", 1);
        assertThat(mapper.toTree(all, settings, null, false, true).categories()).hasSize(2);
        assertThat(mapper.toTree(all, settings, null, false, true).categories().get(1).archived()).isTrue();
    }

    @Test
    void emptyScopeGivesZeroCountsForBothTypes() {
        CategoryTreeResponse t = mapper.toTree(List.of(), Map.of(), null, false, false);
        assertThat(t.categories()).isEmpty();
        assertThat(t.counts()).containsEntry("EXPENSE", 0).containsEntry("INCOME", 0);
    }
}
