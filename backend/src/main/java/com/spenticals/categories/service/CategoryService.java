package com.spenticals.categories.service;

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CategoryTreeResponse;
import com.spenticals.categories.dto.CreateCategoryRequest;
import com.spenticals.categories.dto.UpdateCategoryRequest;
import java.security.Principal;
import java.util.UUID;

/**
 * Every method starts with the group access check (GroupAccessService): non-members get the same 404 as an unknown
 * group, a VIEWER may only read. A category id that is not in scope of the group (another group's custom category,
 * unknown id) is 404 "Category not found".
 */
public interface CategoryService {

    /** Any member: the tree of categories (type null = both types). */
    CategoryTreeResponse list(Principal principal, UUID groupId, String type, boolean includeHidden,
            boolean includeArchived);

    /** ADMIN/EDITOR: creates a custom category or sub-category owned by the group. */
    CategoryResponse create(Principal principal, UUID groupId, CreateCategoryRequest request);

    /** ADMIN/EDITOR: edits a custom category, or sets the group's override of a system category. */
    CategoryResponse update(Principal principal, UUID groupId, UUID categoryId, UpdateCategoryRequest request);

    /** ADMIN/EDITOR: hides (hidden=true) or unhides a category, system or custom, for this group only. */
    CategoryResponse setHidden(Principal principal, UUID groupId, UUID categoryId, boolean hidden);

    /** ADMIN/EDITOR: soft archive of a custom category (idempotent). */
    CategoryResponse archive(Principal principal, UUID groupId, UUID categoryId);

    /** ADMIN/EDITOR: restores an archived custom category (idempotent). */
    CategoryResponse restore(Principal principal, UUID groupId, UUID categoryId);

    /** ADMIN/EDITOR: hard delete of a custom category that was never used and has no sub-categories. */
    void delete(Principal principal, UUID groupId, UUID categoryId);
}
