package com.spenticals.plans.repository;

import com.spenticals.common.enums.PeriodType;
import com.spenticals.plans.entity.Plan;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Deliberately NOT a JpaRepository (same rule as groups and categories): no findById/findAll, so a plan can only be
 * loaded through a query that names the group the caller was authorised for. A plan id of another group is simply
 * "not found".
 */
public interface PlanRepository extends Repository<Plan, UUID> {

    <S extends Plan> S saveAndFlush(S plan);

    void delete(Plan plan);

    void flush();

    @Query("select p from Plan p where p.group.id = :groupId and p.id = :planId")
    Optional<Plan> findInGroup(@Param("groupId") UUID groupId, @Param("planId") UUID planId);

    /** The ACTIVE monthly plan of that month (start_date = first day of the month), if any. */
    default Optional<Plan> findActiveByMonth(UUID groupId, LocalDate start) {
        return findActive(groupId, start, PeriodType.MONTHLY);
    }

    @Query("select p from Plan p where p.group.id = :groupId and p.startDate = :start and p.periodType = :periodType "
            + "and p.archivedAt is null")
    Optional<Plan> findActive(@Param("groupId") UUID groupId, @Param("start") LocalDate start,
            @Param("periodType") PeriodType periodType);

    /** Newest month first, active before archived within a month. */
    @Query("select p from Plan p where p.group.id = :groupId and p.startDate >= :from and p.startDate <= :to "
            + "and (:includeArchived = true or p.archivedAt is null) "
            + "order by p.startDate desc, case when p.archivedAt is null then 0 else 1 end, p.id")
    List<Plan> list(@Param("groupId") UUID groupId, @Param("from") LocalDate from, @Param("to") LocalDate to,
            @Param("includeArchived") boolean includeArchived);

    /** Allocation count and total of every plan of the group that has allocations (one query for a whole list). */
    @Query("select new com.spenticals.plans.repository.PlanAllocationTotals(a.plan.id, count(a), sum(a.allocatedAmount)) "
            + "from BudgetAllocation a where a.plan.group.id = :groupId group by a.plan.id")
    List<PlanAllocationTotals> allocationTotals(@Param("groupId") UUID groupId);

    /** True when any transaction (of any type) is attached to the plan. */
    @Query(value = "select exists (select 1 from transactions where plan_id = :planId)", nativeQuery = true)
    boolean hasTransactions(@Param("planId") UUID planId);

    @Query("select coalesce(sum(a.allocatedAmount), 0) from BudgetAllocation a where a.plan.id = :planId")
    BigDecimal sumAllocations(@Param("planId") UUID planId);
}
