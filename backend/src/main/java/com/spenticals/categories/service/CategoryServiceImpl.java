package com.spenticals.categories.service;

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CategoryTreeResponse;
import com.spenticals.categories.dto.CreateCategoryRequest;
import com.spenticals.categories.dto.UpdateCategoryRequest;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.mapper.CategoryMapper;
import com.spenticals.categories.repository.CategoryGroupSettingRepository;
import com.spenticals.categories.repository.CategoryRepository;
import com.spenticals.categories.validator.CategoryValidator;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CategoryServiceImpl implements CategoryService {

    public static final String NOT_FOUND_MESSAGE = "Category not found";
    public static final String PARENT_NOT_FOUND_MESSAGE = "Parent category not found";
    public static final String DEPTH_MESSAGE = "Sub-categories cannot have their own sub-categories (two levels only)";
    public static final String PARENT_TYPE_MESSAGE = "A sub-category must have the same type as its parent";
    public static final String OWN_PARENT_MESSAGE = "A category cannot be its own parent";
    public static final String PARENT_ARCHIVED_MESSAGE = "The parent category is archived. Restore it first";
    public static final String HAS_CHILDREN_MOVE_MESSAGE =
            "A category with sub-categories cannot become a sub-category. Move or delete its sub-categories first";
    public static final String SYSTEM_EDIT_MESSAGE =
            "System categories can only be customised with displayName, icon and color (for this group only)";
    public static final String CUSTOM_DISPLAY_NAME_MESSAGE = "displayName is only for system categories; use name";
    public static final String NOTHING_TO_UPDATE_MESSAGE = "Provide a field to update";
    public static final String BOTH_PARENT_AND_TOP_MESSAGE = "Send either parentId or makeTopLevel, not both";
    public static final String SYSTEM_ARCHIVE_MESSAGE = "System categories cannot be archived. Hide them instead";
    public static final String SYSTEM_DELETE_MESSAGE = "System categories cannot be deleted. Hide them instead";
    public static final String ARCHIVED_EDIT_MESSAGE = "This category is archived. Restore it before editing it";
    public static final String ACTIVE_CHILDREN_MESSAGE =
            "This category still has sub-categories. Archive or move them first";
    public static final String DELETE_CHILDREN_MESSAGE =
            "This category has sub-categories. Delete or move them first";
    public static final String IN_USE_MESSAGE =
            "This category is used by transactions, budgets or plans and cannot be deleted. Archive it instead";

    private static final Logger log = LoggerFactory.getLogger(CategoryServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final CategoryRepository categoryRepository;
    private final CategoryGroupSettingRepository settingRepository;
    private final CategoryValidator validator;
    private final CategoryMapper mapper;

    public CategoryServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            CategoryRepository categoryRepository, CategoryGroupSettingRepository settingRepository,
            CategoryValidator validator, CategoryMapper mapper) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.categoryRepository = categoryRepository;
        this.settingRepository = settingRepository;
        this.validator = validator;
        this.mapper = mapper;
    }

    /** Everything one group can see: system + own custom categories (archived included) and its overrides. */
    private record Scope(List<Category> all, Map<UUID, Category> byId, Map<UUID, CategoryGroupSetting> settings) {

        CategoryGroupSetting settingOf(Category c) {
            return settings.get(c.getId());
        }

        boolean hasChildren(UUID id) {
            return all.stream().anyMatch(c -> c.getParent() != null && c.getParent().getId().equals(id));
        }

        boolean hasActiveChildren(UUID id) {
            return all.stream().anyMatch(c -> !c.isArchived() && c.getParent() != null && c.getParent().getId().equals(id));
        }
    }

    private Scope load(UUID groupId) {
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

    private static Category require(Scope scope, UUID categoryId) {
        Category c = scope.byId().get(categoryId);
        if (c == null) {
            throw new ResourceNotFoundException(NOT_FOUND_MESSAGE);
        }
        return c;
    }

    /** ADMIN/EDITOR; locks the group row so writes of one group (name checks, moves) are serialised. */
    private GroupAccess writeAccess(Principal principal, UUID groupId) {
        return accessService.requireRoleForUpdate(groupId, currentUserService.requireActiveUser(principal),
                MemberRole.EDITOR);
    }

    private CategoryResponse respond(Scope scope, Category c) {
        return mapper.toResponse(c, scope.settingOf(c), mapper.activeChildCounts(scope.all()).getOrDefault(c.getId(), 0), null);
    }

    // ---- read -----------------------------------------------------------------------------------------------------

    @Override
    @Transactional(readOnly = true)
    public CategoryTreeResponse list(Principal principal, UUID groupId, String type, boolean includeHidden,
            boolean includeArchived) {
        TransactionType filter = validator.parseTypeFilter(type);
        accessService.requireMember(groupId, principal);
        Scope scope = load(groupId);
        return mapper.toTree(scope.all(), scope.settings(), filter, includeHidden, includeArchived);
    }

    // ---- create ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public CategoryResponse create(Principal principal, UUID groupId, CreateCategoryRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        String name = validator.normalizeName(request.name());
        String icon = request.icon() == null ? null : validator.validateIcon(request.icon());
        String color = request.color() == null ? null : validator.validateColor(request.color());
        Scope scope = load(groupId);

        Category parent = null;
        if (request.parentId() != null) {
            parent = resolveParent(scope, request.parentId(), request.type(), null);
        }
        assertNameFree(scope, parent == null ? null : parent.getId(), request.type(), name, null);

        Category c = new Category();
        c.setGroup(access.group());
        c.setParent(parent);
        c.setName(name);
        c.setType(request.type());
        c.setIcon(icon);
        c.setColor(color);
        c.setSystem(false);
        Category saved = saveOrConflict(c, name);
        log.info("category.created groupId={} categoryId={} type={} actorId={}", groupId, saved.getId(),
                saved.getType(), access.user().getId());
        return mapper.toResponse(saved, null, 0, null);
    }

    // ---- update ---------------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public CategoryResponse update(Principal principal, UUID groupId, UUID categoryId, UpdateCategoryRequest request) {
        GroupAccess access = writeAccess(principal, groupId);
        Scope scope = load(groupId);
        Category c = require(scope, categoryId);
        if (CategoryMapper.isSystem(c)) {
            updateSystemOverride(access, scope, c, request);
        } else {
            updateCustom(scope, c, request);
        }
        log.info("category.updated groupId={} categoryId={} system={} actorId={}", groupId, categoryId,
                CategoryMapper.isSystem(c), access.user().getId());
        return respond(scope, c);
    }

    private void updateSystemOverride(GroupAccess access, Scope scope, Category c, UpdateCategoryRequest req) {
        if (req.name() != null || req.parentId() != null || req.makeTopLevel() != null) {
            throw new BadRequestException(SYSTEM_EDIT_MESSAGE);
        }
        if (req.displayName() == null && req.icon() == null && req.color() == null) {
            throw new BadRequestException(NOTHING_TO_UPDATE_MESSAGE);
        }
        CategoryGroupSetting s = scope.settingOf(c);
        if (s == null) {
            s = new CategoryGroupSetting();
            s.setGroup(access.group());
            s.setCategory(c);
        }
        if (req.displayName() != null) {
            if (CategoryValidator.isClear(req.displayName())) {
                s.setDisplayName(null);
            } else {
                String display = validator.normalizeDisplayName(req.displayName());
                assertNameFree(scope, parentIdOf(c), c.getType(), display, c.getId());
                s.setDisplayName(display);
            }
        }
        if (req.icon() != null) {
            s.setIcon(CategoryValidator.isClear(req.icon()) ? null : validator.validateIcon(req.icon()));
        }
        if (req.color() != null) {
            s.setColor(CategoryValidator.isClear(req.color()) ? null : validator.validateColor(req.color()));
        }
        persistSetting(scope, c, s);
    }

    private void updateCustom(Scope scope, Category c, UpdateCategoryRequest req) {
        if (req.displayName() != null) {
            throw new BadRequestException(CUSTOM_DISPLAY_NAME_MESSAGE);
        }
        boolean makeTop = Boolean.TRUE.equals(req.makeTopLevel());
        if (req.name() == null && req.icon() == null && req.color() == null && req.parentId() == null && !makeTop) {
            throw new BadRequestException(NOTHING_TO_UPDATE_MESSAGE);
        }
        if (req.parentId() != null && makeTop) {
            throw new BadRequestException(BOTH_PARENT_AND_TOP_MESSAGE);
        }
        String name = req.name() == null ? c.getName() : validator.normalizeName(req.name());
        String icon = req.icon() == null ? c.getIcon()
                : CategoryValidator.isClear(req.icon()) ? null : validator.validateIcon(req.icon());
        String color = req.color() == null ? c.getColor()
                : CategoryValidator.isClear(req.color()) ? null : validator.validateColor(req.color());
        if (c.isArchived()) {
            throw new ConflictException(ARCHIVED_EDIT_MESSAGE);
        }

        Category parent = c.getParent();
        if (req.parentId() != null) {
            parent = resolveParent(scope, req.parentId(), c.getType(), c);
            if (scope.hasChildren(c.getId())) {
                throw new ConflictException(HAS_CHILDREN_MOVE_MESSAGE);
            }
        } else if (makeTop) {
            parent = null;
        }
        UUID newParentId = parent == null ? null : parent.getId();
        if (!name.equals(c.getName()) || !Objects.equals(newParentId, parentIdOf(c))) {
            assertNameFree(scope, newParentId, c.getType(), name, c.getId());
        }
        c.setName(name);
        c.setIcon(icon);
        c.setColor(color);
        c.setParent(parent);
        saveOrConflict(c, name);
    }

    // ---- hide / unhide --------------------------------------------------------------------------------------------

    @Override
    @Transactional
    public CategoryResponse setHidden(Principal principal, UUID groupId, UUID categoryId, boolean hidden) {
        GroupAccess access = writeAccess(principal, groupId);
        Scope scope = load(groupId);
        Category c = require(scope, categoryId);
        CategoryGroupSetting s = scope.settingOf(c);
        if (s == null) {
            if (!hidden) {
                return respond(scope, c); // nothing to unhide
            }
            s = new CategoryGroupSetting();
            s.setGroup(access.group());
            s.setCategory(c);
        }
        s.setHidden(hidden);
        persistSetting(scope, c, s);
        log.info("category.{} groupId={} categoryId={} actorId={}", hidden ? "hidden" : "unhidden", groupId,
                categoryId, access.user().getId());
        return respond(scope, c);
    }

    // ---- archive / restore / delete ---------------------------------------------------------------------------------

    @Override
    @Transactional
    public CategoryResponse archive(Principal principal, UUID groupId, UUID categoryId) {
        GroupAccess access = writeAccess(principal, groupId);
        Scope scope = load(groupId);
        Category c = require(scope, categoryId);
        if (CategoryMapper.isSystem(c)) {
            throw new ConflictException(SYSTEM_ARCHIVE_MESSAGE);
        }
        if (!c.isArchived()) {
            if (scope.hasActiveChildren(c.getId())) {
                throw new ConflictException(ACTIVE_CHILDREN_MESSAGE);
            }
            c.setArchivedAt(OffsetDateTime.now());
            categoryRepository.saveAndFlush(c);
            log.info("category.archived groupId={} categoryId={} actorId={}", groupId, categoryId, access.user().getId());
        }
        return respond(scope, c);
    }

    @Override
    @Transactional
    public CategoryResponse restore(Principal principal, UUID groupId, UUID categoryId) {
        GroupAccess access = writeAccess(principal, groupId);
        Scope scope = load(groupId);
        Category c = require(scope, categoryId);
        if (CategoryMapper.isSystem(c)) {
            throw new ConflictException(SYSTEM_ARCHIVE_MESSAGE);
        }
        if (c.isArchived()) {
            Category parent = c.getParent() == null ? null : scope.byId().get(c.getParent().getId());
            if (parent != null && parent.isArchived()) {
                throw new ConflictException(PARENT_ARCHIVED_MESSAGE);
            }
            assertNameFree(scope, parentIdOf(c), c.getType(), c.getName(), c.getId());
            c.setArchivedAt(null);
            saveOrConflict(c, c.getName());
            log.info("category.restored groupId={} categoryId={} actorId={}", groupId, categoryId, access.user().getId());
        }
        return respond(scope, c);
    }

    @Override
    @Transactional
    public void delete(Principal principal, UUID groupId, UUID categoryId) {
        GroupAccess access = writeAccess(principal, groupId);
        Scope scope = load(groupId);
        Category c = require(scope, categoryId);
        if (CategoryMapper.isSystem(c)) {
            throw new ConflictException(SYSTEM_DELETE_MESSAGE);
        }
        if (scope.hasChildren(c.getId())) {
            throw new ConflictException(DELETE_CHILDREN_MESSAGE);
        }
        if (categoryRepository.isInUse(c.getId())) {
            throw new ConflictException(IN_USE_MESSAGE);
        }
        CategoryGroupSetting own = scope.settingOf(c);
        if (own != null) {
            settingRepository.delete(own); // the row is managed in this session: delete the entity, not a bulk query
            scope.settings().remove(c.getId());
        }
        categoryRepository.delete(c);
        categoryRepository.flush();
        log.info("category.deleted groupId={} categoryId={} actorId={}", groupId, categoryId, access.user().getId());
    }

    // ---- shared rules -----------------------------------------------------------------------------------------------

    private static UUID parentIdOf(Category c) {
        return c.getParent() == null ? null : c.getParent().getId();
    }

    /**
     * The parent must be a TOP-LEVEL category in scope of this group (system, or the group's own: another group's id
     * is not in scope and so is a 404), of the same type, not archived, and not the category itself.
     */
    private Category resolveParent(Scope scope, UUID parentId, TransactionType type, Category self) {
        Category p = scope.byId().get(parentId);
        if (p == null) {
            throw new ResourceNotFoundException(PARENT_NOT_FOUND_MESSAGE);
        }
        if (self != null && p.getId().equals(self.getId())) {
            throw new BadRequestException(OWN_PARENT_MESSAGE);
        }
        if (p.getParent() != null) {
            throw new BadRequestException(DEPTH_MESSAGE);
        }
        if (p.getType() != type) {
            throw new BadRequestException(PARENT_TYPE_MESSAGE);
        }
        if (p.isArchived()) {
            throw new ConflictException(PARENT_ARCHIVED_MESSAGE);
        }
        return p;
    }

    /**
     * Case-insensitive sibling uniqueness inside the group's scope: among the non-archived categories with the same
     * parent and type, system ones included, comparing both the effective (overridden) name and the original system
     * name. The group row is locked by {@link #writeAccess}, so two requests of one group cannot both pass this check.
     * The unique indexes of migration V4 are the safety net for custom-vs-custom.
     */
    private void assertNameFree(Scope scope, UUID parentId, TransactionType type, String name, UUID excludeId) {
        String key = name.toLowerCase(Locale.ROOT);
        for (Category sibling : scope.all()) {
            if (sibling.getId().equals(excludeId) || sibling.isArchived() || sibling.getType() != type
                    || !Objects.equals(parentIdOf(sibling), parentId)) {
                continue;
            }
            String effective = CategoryMapper.effectiveName(sibling, scope.settingOf(sibling));
            if (effective.toLowerCase(Locale.ROOT).equals(key)
                    || (CategoryMapper.isSystem(sibling) && sibling.getName().toLowerCase(Locale.ROOT).equals(key))) {
                throw duplicate(name);
            }
        }
    }

    private static ConflictException duplicate(String name) {
        return new ConflictException("A category named '" + name + "' already exists here");
    }

    private Category saveOrConflict(Category c, String name) {
        try {
            return categoryRepository.saveAndFlush(c);
        } catch (DataIntegrityViolationException e) {
            throw duplicate(name);
        }
    }

    /** Saves the override row, or deletes it when it no longer holds anything. */
    private void persistSetting(Scope scope, Category c, CategoryGroupSetting s) {
        if (s.isEmpty()) {
            if (s.getId() != null) {
                settingRepository.delete(s);
            }
            scope.settings().remove(c.getId());
        } else {
            scope.settings().put(c.getId(), settingRepository.saveAndFlush(s));
        }
    }
}
