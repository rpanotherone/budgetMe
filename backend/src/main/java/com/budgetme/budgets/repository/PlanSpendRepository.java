package com.budgetme.budgets.repository;

import com.budgetme.transactions.entity.Transaction;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Spending of a plan, read from the transactions table (module 5 fills it). One aggregate query per summary.
 *
 * <p>Query plan assumptions: the filter {@code plan_id = ? and txn_date between ? and ?} is served by
 * {@code idx_transactions_plan_txn_date (plan_id, txn_date)} from V1; the left join to categories is a primary key
 * lookup per distinct category in the group result (a handful of rows), so the cost is proportional to the
 * transactions of ONE plan and independent of the number of categories or allocations.
 */
public interface PlanSpendRepository extends Repository<Transaction, UUID> {

    interface SpendRow {
        UUID getCategoryId();

        UUID getParentId();

        BigDecimal getSpent();
    }

    /**
     * EXPENSE transactions of the plan whose date lies inside the plan period (both ends inclusive), summed per
     * category together with the category's parent id (for the roll-up of sub-categories). INCOME, soft-deleted rows and transactions of
     * other plans are never counted (module 5 soft delete, B-7). A transaction without a category comes back with a null category id.
     */
    @Query(value = "select t.category_id as categoryId, c.parent_id as parentId, sum(t.amount) as spent "
            + "from transactions t left join categories c on c.id = t.category_id "
            + "where t.plan_id = :planId and t.type = cast('EXPENSE' as txn_type) "
            + "and t.txn_date >= :start and t.txn_date <= :end and t.deleted_at is null "
            + "group by t.category_id, c.parent_id", nativeQuery = true)
    List<SpendRow> spentByCategory(@Param("planId") UUID planId, @Param("start") LocalDate start,
            @Param("end") LocalDate end);
}
