package com.spenticals.budgets.repository;

import com.spenticals.budgets.entity.BudgetAllocation;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Deliberately NOT a JpaRepository. Allocations are only ever read through a plan id that the service already
 * resolved inside an authorised group (PlanRepository.findInGroup), never by their own id.
 */
public interface BudgetAllocationRepository extends Repository<BudgetAllocation, UUID> {

    <S extends BudgetAllocation> S saveAndFlush(S allocation);

    void delete(BudgetAllocation allocation);

    void flush();

    /** Allocations of one plan with category and parent category (one query). */
    @Query("select a from BudgetAllocation a join fetch a.category c left join fetch c.parent "
            + "where a.plan.id = :planId order by a.allocatedAmount desc, a.id")
    List<BudgetAllocation> findAllOfPlan(@Param("planId") UUID planId);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("delete from BudgetAllocation a where a.plan.id = :planId")
    int deleteAllOfPlan(@Param("planId") UUID planId);
}
