package com.spenticals.categories.controller;

import com.spenticals.categories.dto.CategoryResponse;
import com.spenticals.categories.dto.CategoryTreeResponse;
import com.spenticals.categories.dto.CreateCategoryRequest;
import com.spenticals.categories.dto.UpdateCategoryRequest;
import com.spenticals.categories.service.CategoryService;
import com.spenticals.common.web.ApiResponse;
import jakarta.validation.Valid;
import java.security.Principal;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/groups/{groupId}/categories")
public class CategoryController {

    private final CategoryService categoryService;

    public CategoryController(CategoryService categoryService) {
        this.categoryService = categoryService;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<CategoryTreeResponse>> list(Principal principal, @PathVariable UUID groupId,
            @RequestParam(required = false) String type,
            @RequestParam(defaultValue = "false") boolean includeHidden,
            @RequestParam(defaultValue = "false") boolean includeArchived) {
        return ResponseEntity.ok(ApiResponse.success("Categories fetched",
                categoryService.list(principal, groupId, type, includeHidden, includeArchived)));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<CategoryResponse>> create(Principal principal, @PathVariable UUID groupId,
            @Valid @RequestBody CreateCategoryRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Category created", categoryService.create(principal, groupId, request)));
    }

    @PatchMapping("/{categoryId}")
    public ResponseEntity<ApiResponse<CategoryResponse>> update(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID categoryId, @Valid @RequestBody UpdateCategoryRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Category updated",
                categoryService.update(principal, groupId, categoryId, request)));
    }

    @PostMapping("/{categoryId}/hide")
    public ResponseEntity<ApiResponse<CategoryResponse>> hide(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID categoryId) {
        return ResponseEntity.ok(ApiResponse.success("Category hidden",
                categoryService.setHidden(principal, groupId, categoryId, true)));
    }

    @PostMapping("/{categoryId}/unhide")
    public ResponseEntity<ApiResponse<CategoryResponse>> unhide(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID categoryId) {
        return ResponseEntity.ok(ApiResponse.success("Category unhidden",
                categoryService.setHidden(principal, groupId, categoryId, false)));
    }

    @PostMapping("/{categoryId}/archive")
    public ResponseEntity<ApiResponse<CategoryResponse>> archive(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID categoryId) {
        return ResponseEntity.ok(ApiResponse.success("Category archived",
                categoryService.archive(principal, groupId, categoryId)));
    }

    @PostMapping("/{categoryId}/restore")
    public ResponseEntity<ApiResponse<CategoryResponse>> restore(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID categoryId) {
        return ResponseEntity.ok(ApiResponse.success("Category restored",
                categoryService.restore(principal, groupId, categoryId)));
    }

    @DeleteMapping("/{categoryId}")
    public ResponseEntity<ApiResponse<Void>> delete(Principal principal, @PathVariable UUID groupId,
            @PathVariable UUID categoryId) {
        categoryService.delete(principal, groupId, categoryId);
        return ResponseEntity.ok(ApiResponse.success("Category deleted", null));
    }
}
