package com.spenticals.categories.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CreateCategoryRequest;
import com.spenticals.categories.dto.UpdateCategoryRequest;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.mapper.CategoryMapper;
import com.spenticals.categories.repository.CategoryGroupSettingRepository;
import com.spenticals.categories.repository.CategoryRepository;
import com.spenticals.categories.validator.CategoryValidator;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;

/** Every rule of the categories service with mocked repositories (no database). */
@ExtendWith(MockitoExtension.class)
class CategoryServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private CategoryRepository categoryRepository;
    @Mock
    private CategoryGroupSettingRepository settingRepository;

    private CategoryServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private User user;
    private Group group;
    private final List<Category> scope = new ArrayList<>();
    private final List<CategoryGroupSetting> settings = new ArrayList<>();

    @BeforeEach
    void setUp() {
        service = new CategoryServiceImpl(currentUserService, accessService, categoryRepository, settingRepository,
                new CategoryValidator(), new CategoryMapper());
        user = new User();
        user.setId(UUID.randomUUID());
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        lenient().when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), any(MemberRole.class)))
                .thenReturn(new GroupAccess(group, null, user));
        lenient().when(accessService.requireMember(eq(group.getId()), any(Principal.class)))
                .thenReturn(new GroupAccess(group, null, user));
        lenient().when(categoryRepository.findAllInScope(group.getId())).thenAnswer(i -> List.copyOf(scope));
        lenient().when(settingRepository.findAllOfGroup(group.getId())).thenAnswer(i -> List.copyOf(settings));
        lenient().when(categoryRepository.saveAndFlush(any(Category.class))).thenAnswer(i -> {
            Category c = i.getArgument(0);
            if (c.getId() == null) {
                c.setId(UUID.randomUUID());
            }
            return c;
        });
        lenient().when(settingRepository.saveAndFlush(any(CategoryGroupSetting.class))).thenAnswer(i -> {
            CategoryGroupSetting s = i.getArgument(0);
            if (s.getId() == null) {
                s.setId(UUID.randomUUID());
            }
            return s;
        });
    }

    // ---- fixtures ----------------------------------------------------------------------------------------------------

    private Category system(String name, TransactionType type, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setName(name);
        c.setType(type);
        c.setParent(parent);
        c.setSystem(true);
        scope.add(c);
        return c;
    }

    private Category custom(String name, TransactionType type, Category parent) {
        Category c = new Category();
        c.setId(UUID.randomUUID());
        c.setGroup(group);
        c.setName(name);
        c.setType(type);
        c.setParent(parent);
        scope.add(c);
        return c;
    }

    private CategoryGroupSetting setting(Category c) {
        CategoryGroupSetting s = new CategoryGroupSetting();
        s.setId(UUID.randomUUID());
        s.setGroup(group);
        s.setCategory(c);
        settings.add(s);
        return s;
    }

    private CreateCategoryRequest create(String name, TransactionType type, UUID parent) {
        return new CreateCategoryRequest(name, type, parent, null, null);
    }

    private UpdateCategoryRequest update(String name, String displayName, String icon, String color, UUID parent,
            Boolean top) {
        return new UpdateCategoryRequest(name, displayName, icon, color, parent, top);
    }

    // ---- access ------------------------------------------------------------------------------------------------------

    @Test
    void everyWriteRequiresEditorAndAViewerIsRefusedBeforeAnythingIsRead() {
        when(accessService.requireRoleForUpdate(eq(group.getId()), eq(user), eq(MemberRole.EDITOR)))
                .thenThrow(new ForbiddenException("no"));
        UUID id = UUID.randomUUID();
        UpdateCategoryRequest u = update("x", null, null, null, null, null);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("A", TransactionType.EXPENSE, null)))
                .isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), id, u)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.setHidden(principal, group.getId(), id, true)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.setHidden(principal, group.getId(), id, false)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.archive(principal, group.getId(), id)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.restore(principal, group.getId(), id)).isInstanceOf(ForbiddenException.class);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), id)).isInstanceOf(ForbiddenException.class);
        verify(categoryRepository, never()).saveAndFlush(any(Category.class));
        verify(categoryRepository, never()).findAllInScope(any());
        verify(categoryRepository, never()).delete(any());
    }

    @Test
    void nonMemberGets404FromTheGroupCheckForReadsAndWrites() {
        when(accessService.requireMember(eq(group.getId()), any(Principal.class)))
                .thenThrow(new ResourceNotFoundException("Group not found"));
        assertThatThrownBy(() -> service.list(principal, group.getId(), null, false, false))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Group not found");
        verify(categoryRepository, never()).findAllInScope(any());
    }

    @Test
    void listRejectsAnUnknownTypeFilter() {
        assertThatThrownBy(() -> service.list(principal, group.getId(), "SAVINGS", false, false))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryValidator.TYPE_MESSAGE);
    }

    // ---- create ------------------------------------------------------------------------------------------------------

    @Test
    void createStoresACustomCategoryOwnedByTheGroupWithNormalisedValues() {
        CategoryResponse r = service.create(principal, group.getId(),
                new CreateCategoryRequest("  Pet  care ", TransactionType.EXPENSE, null, "home", "#abcdef"));

        ArgumentCaptor<Category> saved = ArgumentCaptor.forClass(Category.class);
        verify(categoryRepository).saveAndFlush(saved.capture());
        Category c = saved.getValue();
        assertThat(c.getGroup()).isSameAs(group);
        assertThat(c.isSystem()).isFalse();
        assertThat(c.getName()).isEqualTo("Pet  care");
        assertThat(c.getColor()).isEqualTo("#ABCDEF");
        assertThat(c.getIcon()).isEqualTo("home");
        assertThat(c.getParent()).isNull();
        assertThat(r.isSystem()).isFalse();
        assertThat(r.name()).isEqualTo("Pet  care");
        assertThat(r.defaultName()).isNull();
        assertThat(r.childCount()).isZero();
    }

    @Test
    void createValidatesNameIconAndColourBeforeWriting() {
        for (String bad : new String[] {"", "   ", "a".repeat(101), "bad\u0000name"}) {
            assertThatThrownBy(() -> service.create(principal, group.getId(), create(bad, TransactionType.EXPENSE, null)))
                    .isInstanceOf(BadRequestException.class);
        }
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                new CreateCategoryRequest("A", TransactionType.EXPENSE, null, "rocket", null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryValidator.ICON_MESSAGE);
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                new CreateCategoryRequest("A", TransactionType.EXPENSE, null, null, "red")))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryValidator.COLOR_MESSAGE);
        verify(categoryRepository, never()).saveAndFlush(any(Category.class));
    }

    @Test
    void createUnderATopLevelParentOfTheSameTypeWorksForSystemAndCustomParents() {
        Category sysParent = system("Groceries", TransactionType.EXPENSE, null);
        Category ownParent = custom("Pets", TransactionType.EXPENSE, null);
        assertThat(service.create(principal, group.getId(), create("Treats", TransactionType.EXPENSE, sysParent.getId()))
                .parentId()).isEqualTo(sysParent.getId());
        assertThat(service.create(principal, group.getId(), create("Food", TransactionType.EXPENSE, ownParent.getId()))
                .parentId()).isEqualTo(ownParent.getId());
    }

    @Test
    void createRefusesAChildOfAChildAsDepthViolation() {
        Category top = custom("Pets", TransactionType.EXPENSE, null);
        Category child = custom("Food", TransactionType.EXPENSE, top);
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                create("Dry food", TransactionType.EXPENSE, child.getId())))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.DEPTH_MESSAGE);
    }

    @Test
    void createRefusesATypeThatDiffersFromTheParent() {
        Category top = system("Salary", TransactionType.INCOME, null);
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                create("Extra", TransactionType.EXPENSE, top.getId())))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.PARENT_TYPE_MESSAGE);
    }

    @Test
    void createRefusesAnUnknownOrForeignParentAsNotFound() {
        // a category of another group is simply not in scope
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                create("A", TransactionType.EXPENSE, UUID.randomUUID())))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(CategoryServiceImpl.PARENT_NOT_FOUND_MESSAGE);
    }

    @Test
    void createRefusesAnArchivedParent() {
        Category top = custom("Old", TransactionType.EXPENSE, null);
        top.setArchivedAt(OffsetDateTime.now());
        assertThatThrownBy(() -> service.create(principal, group.getId(),
                create("A", TransactionType.EXPENSE, top.getId())))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.PARENT_ARCHIVED_MESSAGE);
    }

    @Test
    void createRefusesADuplicateSiblingNameIgnoringCaseAgainstSystemAndCustomNames() {
        system("Groceries", TransactionType.EXPENSE, null);
        custom("Pets", TransactionType.EXPENSE, null);
        for (String dup : new String[] {"groceries", "GROCERIES", " Groceries ", "pets", "PETS"}) {
            assertThatThrownBy(() -> service.create(principal, group.getId(), create(dup, TransactionType.EXPENSE, null)))
                    .as(dup).isInstanceOf(ConflictException.class).hasMessageContaining("already exists");
        }
        verify(categoryRepository, never()).saveAndFlush(any(Category.class));
    }

    @Test
    void sameNameIsFineForAnotherTypeAnotherParentOrAnArchivedSibling() {
        system("Gifts", TransactionType.EXPENSE, null);
        Category a = custom("A", TransactionType.EXPENSE, null);
        Category b = custom("B", TransactionType.EXPENSE, null);
        custom("Dup", TransactionType.EXPENSE, a);
        Category archived = custom("Gone", TransactionType.EXPENSE, null);
        archived.setArchivedAt(OffsetDateTime.now());

        service.create(principal, group.getId(), create("Gifts", TransactionType.INCOME, null)); // other type
        service.create(principal, group.getId(), create("Dup", TransactionType.EXPENSE, b.getId())); // other parent
        service.create(principal, group.getId(), create("Gone", TransactionType.EXPENSE, null)); // archived sibling
        service.create(principal, group.getId(), create("Gifts", TransactionType.EXPENSE, a.getId())); // as a child
    }

    @Test
    void createComparesAgainstTheOverriddenAndTheOriginalSystemName() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        setting(sys).setDisplayName("Food");
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("food", TransactionType.EXPENSE, null)))
                .isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("groceries", TransactionType.EXPENSE, null)))
                .isInstanceOf(ConflictException.class);
    }

    @Test
    void createTurnsADatabaseDuplicateIntoTheFriendly409() {
        when(categoryRepository.saveAndFlush(any(Category.class))).thenThrow(new DataIntegrityViolationException("uq"));
        assertThatThrownBy(() -> service.create(principal, group.getId(), create("A", TransactionType.EXPENSE, null)))
                .isInstanceOf(ConflictException.class).hasMessageContaining("already exists");
    }

    // ---- update: custom ----------------------------------------------------------------------------------------------

    @Test
    void updateCustomChangesNameIconAndColourAndClearsWithBlank() {
        Category c = custom("Pets", TransactionType.EXPENSE, null);
        c.setIcon("home");
        c.setColor("#112233");

        CategoryResponse r = service.update(principal, group.getId(), c.getId(),
                update(" Pet care ", null, "", "#AABBCC", null, null));

        assertThat(c.getName()).isEqualTo("Pet care");
        assertThat(c.getIcon()).isNull();
        assertThat(c.getColor()).isEqualTo("#AABBCC");
        assertThat(r.name()).isEqualTo("Pet care");
    }

    @Test
    void updateCustomRefusesEmptyBodyDisplayNameAndBothMoveForms() {
        Category c = custom("Pets", TransactionType.EXPENSE, null);
        Category p = custom("Other", TransactionType.EXPENSE, null);
        assertThatThrownBy(() -> service.update(principal, group.getId(), c.getId(), update(null, null, null, null, null, null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.NOTHING_TO_UPDATE_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), c.getId(), update(null, null, null, null, null, false)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), c.getId(), update(null, "X", null, null, null, null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.CUSTOM_DISPLAY_NAME_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), c.getId(), update(null, null, null, null, p.getId(), true)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.BOTH_PARENT_AND_TOP_MESSAGE);
    }

    @Test
    void updateCustomRenameToASiblingNameIs409ButKeepingOwnNameIsFine() {
        Category a = custom("A", TransactionType.EXPENSE, null);
        custom("B", TransactionType.EXPENSE, null);
        assertThatThrownBy(() -> service.update(principal, group.getId(), a.getId(), update("b", null, null, null, null, null)))
                .isInstanceOf(ConflictException.class);
        service.update(principal, group.getId(), a.getId(), update("A", null, "home", null, null, null)); // same name
        service.update(principal, group.getId(), a.getId(), update("a", null, null, null, null, null)); // case change of self
    }

    @Test
    void updateCustomMoveUnderATopLevelParentOfTheSameType() {
        Category top = system("Groceries", TransactionType.EXPENSE, null);
        Category c = custom("Snacks", TransactionType.EXPENSE, null);
        CategoryResponse r = service.update(principal, group.getId(), c.getId(),
                update(null, null, null, null, top.getId(), null));
        assertThat(r.parentId()).isEqualTo(top.getId());
        assertThat(c.getParent()).isSameAs(top);
    }

    @Test
    void updateCustomMoveToTopLevelWorks() {
        Category top = custom("Pets", TransactionType.EXPENSE, null);
        Category c = custom("Food", TransactionType.EXPENSE, top);
        CategoryResponse r = service.update(principal, group.getId(), c.getId(),
                update(null, null, null, null, null, true));
        assertThat(r.parentId()).isNull();
    }

    @Test
    void updateCustomMoveRules() {
        Category top = custom("Pets", TransactionType.EXPENSE, null);
        Category child = custom("Food", TransactionType.EXPENSE, top);
        Category withKids = custom("Home", TransactionType.EXPENSE, null);
        custom("Rent", TransactionType.EXPENSE, withKids);
        Category income = custom("Pay", TransactionType.INCOME, null);
        Category lone = custom("Lone", TransactionType.EXPENSE, null);

        assertThatThrownBy(() -> service.update(principal, group.getId(), lone.getId(),
                update(null, null, null, null, lone.getId(), null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.OWN_PARENT_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), lone.getId(),
                update(null, null, null, null, child.getId(), null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.DEPTH_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), lone.getId(),
                update(null, null, null, null, income.getId(), null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.PARENT_TYPE_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), withKids.getId(),
                update(null, null, null, null, top.getId(), null)))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.HAS_CHILDREN_MOVE_MESSAGE);
        assertThatThrownBy(() -> service.update(principal, group.getId(), lone.getId(),
                update(null, null, null, null, UUID.randomUUID(), null)))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void updateCustomMoveIntoALocationWithTheSameNameIs409() {
        Category top = custom("Pets", TransactionType.EXPENSE, null);
        custom("Food", TransactionType.EXPENSE, top);
        Category loose = custom("Food", TransactionType.EXPENSE, null);
        assertThatThrownBy(() -> service.update(principal, group.getId(), loose.getId(),
                update(null, null, null, null, top.getId(), null))).isInstanceOf(ConflictException.class);
    }

    @Test
    void anArchivedCustomCategoryCannotBeEdited() {
        Category c = custom("Old", TransactionType.EXPENSE, null);
        c.setArchivedAt(OffsetDateTime.now());
        assertThatThrownBy(() -> service.update(principal, group.getId(), c.getId(), update("New", null, null, null, null, null)))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.ARCHIVED_EDIT_MESSAGE);
    }

    @Test
    void updateOfAnUnknownCategoryIs404() {
        assertThatThrownBy(() -> service.update(principal, group.getId(), UUID.randomUUID(),
                update("x", null, null, null, null, null))).isInstanceOf(ResourceNotFoundException.class)
                .hasMessage(CategoryServiceImpl.NOT_FOUND_MESSAGE);
    }

    // ---- update: system override ---------------------------------------------------------------------------------------

    @Test
    void updateSystemCreatesAnOverrideRowAndNeverTouchesTheSharedCategory() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        sys.setIcon("shopping_cart");
        sys.setColor("#10B981");

        CategoryResponse r = service.update(principal, group.getId(), sys.getId(),
                update(null, " Food ", "home", "#ff0000", null, null));

        ArgumentCaptor<CategoryGroupSetting> s = ArgumentCaptor.forClass(CategoryGroupSetting.class);
        verify(settingRepository).saveAndFlush(s.capture());
        assertThat(s.getValue().getGroup()).isSameAs(group);
        assertThat(s.getValue().getCategory()).isSameAs(sys);
        assertThat(s.getValue().getDisplayName()).isEqualTo("Food");
        assertThat(s.getValue().getIcon()).isEqualTo("home");
        assertThat(s.getValue().getColor()).isEqualTo("#FF0000");
        verify(categoryRepository, never()).saveAndFlush(any(Category.class));
        assertThat(sys.getName()).isEqualTo("Groceries");
        assertThat(sys.getIcon()).isEqualTo("shopping_cart");
        assertThat(r.name()).isEqualTo("Food");
        assertThat(r.defaultName()).isEqualTo("Groceries");
        assertThat(r.icon()).isEqualTo("home");
        assertThat(r.color()).isEqualTo("#FF0000");
        assertThat(r.overridden()).isTrue();
        assertThat(r.isSystem()).isTrue();
    }

    @Test
    void updateSystemRefusesNameParentAndMoveFieldsAndAnEmptyBody() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        Category other = system("Transport", TransactionType.EXPENSE, null);
        for (UpdateCategoryRequest bad : List.of(update("New", null, null, null, null, null),
                update(null, "X", null, null, other.getId(), null), update(null, "X", null, null, null, true))) {
            assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), bad))
                    .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.SYSTEM_EDIT_MESSAGE);
        }
        assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), update(null, null, null, null, null, null)))
                .isInstanceOf(BadRequestException.class).hasMessage(CategoryServiceImpl.NOTHING_TO_UPDATE_MESSAGE);
        verify(settingRepository, never()).saveAndFlush(any(CategoryGroupSetting.class));
    }

    @Test
    void updateSystemDisplayNameMustBeFreeAmongSiblingsAndValid() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        system("Transport", TransactionType.EXPENSE, null);
        custom("Pets", TransactionType.EXPENSE, null);
        assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), update(null, "transport", null, null, null, null)))
                .isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), update(null, "PETS", null, null, null, null)))
                .isInstanceOf(ConflictException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), update(null, "a".repeat(101), null, null, null, null)))
                .isInstanceOf(BadRequestException.class);
        // renaming to its own default name (different case) is fine
        service.update(principal, group.getId(), sys.getId(), update(null, "GROCERIES", null, null, null, null));
    }

    @Test
    void updateSystemBlankValuesRemoveTheOverridesAndAnEmptyRowIsDeleted() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        CategoryGroupSetting s = setting(sys);
        s.setDisplayName("Food");
        s.setIcon("home");

        service.update(principal, group.getId(), sys.getId(), update(null, "", "", null, null, null));

        verify(settingRepository).delete(s);
        verify(settingRepository, never()).saveAndFlush(any(CategoryGroupSetting.class));
    }

    @Test
    void updateSystemKeepsTheRowWhileTheCategoryIsStillHidden() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        CategoryGroupSetting s = setting(sys);
        s.setDisplayName("Food");
        s.setHidden(true);
        service.update(principal, group.getId(), sys.getId(), update(null, " ", null, null, null, null));
        verify(settingRepository, never()).delete(any());
        assertThat(s.getDisplayName()).isNull();
        assertThat(s.isHidden()).isTrue();
    }

    @Test
    void updateSystemRejectsABadIconOrColour() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), update(null, null, "nope", null, null, null)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.update(principal, group.getId(), sys.getId(), update(null, null, null, "#12345", null, null)))
                .isInstanceOf(BadRequestException.class);
    }

    // ---- hide / unhide -----------------------------------------------------------------------------------------------

    @Test
    void hideCreatesTheRowForSystemAndCustomAndUnhideRemovesTheEmptyRow() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        Category own = custom("Pets", TransactionType.EXPENSE, null);

        assertThat(service.setHidden(principal, group.getId(), sys.getId(), true).hidden()).isTrue();
        assertThat(service.setHidden(principal, group.getId(), own.getId(), true).hidden()).isTrue();
        verify(settingRepository, org.mockito.Mockito.times(2)).saveAndFlush(any(CategoryGroupSetting.class));

        CategoryGroupSetting s = setting(sys);
        s.setHidden(true);
        assertThat(service.setHidden(principal, group.getId(), sys.getId(), false).hidden()).isFalse();
        verify(settingRepository).delete(s);
    }

    @Test
    void unhideOfACategoryThatWasNeverHiddenChangesNothing() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        assertThat(service.setHidden(principal, group.getId(), sys.getId(), false).hidden()).isFalse();
        verify(settingRepository, never()).saveAndFlush(any(CategoryGroupSetting.class));
    }

    @Test
    void hideOfAnUnknownCategoryIs404() {
        assertThatThrownBy(() -> service.setHidden(principal, group.getId(), UUID.randomUUID(), true))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    // ---- archive / restore ---------------------------------------------------------------------------------------------

    @Test
    void archiveSetsTheTimestampAndIsIdempotent() {
        Category c = custom("Pets", TransactionType.EXPENSE, null);
        assertThat(service.archive(principal, group.getId(), c.getId()).archived()).isTrue();
        assertThat(c.getArchivedAt()).isNotNull();
        OffsetDateTime first = c.getArchivedAt();
        assertThat(service.archive(principal, group.getId(), c.getId()).archived()).isTrue();
        assertThat(c.getArchivedAt()).isEqualTo(first);
    }

    @Test
    void archiveOfASystemCategoryIs409() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        assertThatThrownBy(() -> service.archive(principal, group.getId(), sys.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.SYSTEM_ARCHIVE_MESSAGE);
        assertThatThrownBy(() -> service.restore(principal, group.getId(), sys.getId()))
                .isInstanceOf(ConflictException.class);
        assertThat(sys.getArchivedAt()).isNull();
    }

    @Test
    void archiveIsRefusedWhileActiveChildrenExistButAllowedWhenTheyAreArchived() {
        Category top = custom("Pets", TransactionType.EXPENSE, null);
        Category kid = custom("Food", TransactionType.EXPENSE, top);
        assertThatThrownBy(() -> service.archive(principal, group.getId(), top.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.ACTIVE_CHILDREN_MESSAGE);
        kid.setArchivedAt(OffsetDateTime.now());
        assertThat(service.archive(principal, group.getId(), top.getId()).archived()).isTrue();
    }

    @Test
    void archiveIsAllowedEvenWhenTheCategoryIsInUse() {
        Category c = custom("Pets", TransactionType.EXPENSE, null);
        lenient().when(categoryRepository.isInUse(c.getId())).thenReturn(true);
        assertThat(service.archive(principal, group.getId(), c.getId()).archived()).isTrue();
    }

    @Test
    void restoreClearsTheTimestampUnlessTheParentIsArchivedOrTheNameIsTaken() {
        Category top = custom("Pets", TransactionType.EXPENSE, null);
        Category kid = custom("Food", TransactionType.EXPENSE, top);
        top.setArchivedAt(OffsetDateTime.now());
        kid.setArchivedAt(OffsetDateTime.now());
        assertThatThrownBy(() -> service.restore(principal, group.getId(), kid.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.PARENT_ARCHIVED_MESSAGE);

        assertThat(service.restore(principal, group.getId(), top.getId()).archived()).isFalse();
        assertThat(service.restore(principal, group.getId(), kid.getId()).archived()).isFalse();
        assertThat(service.restore(principal, group.getId(), kid.getId()).archived()).isFalse(); // idempotent

        Category dupOld = custom("Gone", TransactionType.EXPENSE, null);
        dupOld.setArchivedAt(OffsetDateTime.now());
        custom("gone", TransactionType.EXPENSE, null); // someone took the name meanwhile
        assertThatThrownBy(() -> service.restore(principal, group.getId(), dupOld.getId()))
                .isInstanceOf(ConflictException.class).hasMessageContaining("already exists");
        assertThat(dupOld.isArchived()).isTrue();
    }

    // ---- delete ------------------------------------------------------------------------------------------------------

    @Test
    void deleteRemovesAnUnusedCustomCategoryAndItsOverrideRows() {
        Category c = custom("Pets", TransactionType.EXPENSE, null);
        CategoryGroupSetting s = setting(c);
        s.setHidden(true);
        when(categoryRepository.isInUse(c.getId())).thenReturn(false);
        service.delete(principal, group.getId(), c.getId());
        verify(settingRepository).delete(s);
        verify(categoryRepository).delete(c);
    }

    @Test
    void deleteIsRefusedForASystemCategoryAUsedCategoryAndOneWithSubCategories() {
        Category sys = system("Groceries", TransactionType.EXPENSE, null);
        Category used = custom("Pets", TransactionType.EXPENSE, null);
        Category parent = custom("Home", TransactionType.EXPENSE, null);
        custom("Rent", TransactionType.EXPENSE, parent);
        when(categoryRepository.isInUse(used.getId())).thenReturn(true);

        assertThatThrownBy(() -> service.delete(principal, group.getId(), sys.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.SYSTEM_DELETE_MESSAGE);
        assertThatThrownBy(() -> service.delete(principal, group.getId(), used.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.IN_USE_MESSAGE)
                .hasMessageContaining("Archive it instead");
        assertThatThrownBy(() -> service.delete(principal, group.getId(), parent.getId()))
                .isInstanceOf(ConflictException.class).hasMessage(CategoryServiceImpl.DELETE_CHILDREN_MESSAGE);
        verify(categoryRepository, never()).delete(any());
        verify(settingRepository, never()).delete(any());
    }

    @Test
    void deleteOfAnUnknownCategoryIs404() {
        assertThatThrownBy(() -> service.delete(principal, group.getId(), UUID.randomUUID()))
                .isInstanceOf(ResourceNotFoundException.class);
    }
}
