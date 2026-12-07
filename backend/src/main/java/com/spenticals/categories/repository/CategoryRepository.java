package com.spenticals.categories.repository;

import com.spenticals.categories.entity.Category;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Deliberately NOT a JpaRepository (same rule as the groups repositories): no findById/findAll, so a category can only
 * be loaded through a query that names the group it was authorised for. "In scope of a group" means the shared system
 * categories plus that group's own custom categories; another group's custom category is never in scope.
 */
public interface CategoryRepository extends Repository<Category, UUID> {

    <S extends Category> S saveAndFlush(S category);

    void delete(Category category);

    void flush();

    /** Every category in scope of the group (system + custom, archived included), parents fetched. */
    @Query("select c from Category c left join fetch c.parent where c.group.id = :groupId or c.group is null")
    List<Category> findAllInScope(@Param("groupId") UUID groupId);

    @Query("select count(c) from Category c where c.parent.id = :id")
    long countChildren(@Param("id") UUID id);

    /**
     * True when a transaction, a budget allocation or a plan references the category. Later modules that add tables
     * with a category reference must add them here.
     */
    @Query(value = "select exists (select 1 from transactions where category_id = :id) "
            + "or exists (select 1 from budget_allocations where category_id = :id) "
            + "or exists (select 1 from plans where plan_category_id = :id)", nativeQuery = true)
    boolean isInUse(@Param("id") UUID id);
}
