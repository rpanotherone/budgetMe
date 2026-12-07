package com.spenticals.budgets.repository;

import com.spenticals.transactions.entity.Transaction;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Spending of a plan period, read from the transactions table. One aggregate query per summary.
 *
 * <p>Spend is counted by (group, month of {@code txn_date} inside the plan period, category), NOT by the transaction's
 * {@code plan_id} link: expenses written before the plan existed, or while another plan of that month was archived, are
 * counted by the current plan. Query plan assumptions: the filter {@code group_id = ? and txn_date between ? and ?} is
 * served by the partial index on {@code (group_id, txn_date)}; the left join to categories is a primary key lookup per
 * distinct category in the group result (a handful of rows).
 */
public interface PlanSpendRepository extends Repository<Transaction, UUID> {

    interface SpendRow {
        UUID getCategoryId();

        UUID getParentId();

        BigDecimal getSpent();
    }

    /**
     * EXPENSE transactions of the group whose date lies inside the plan period (both ends inclusive), summed per
     * category together with the category's parent id (for the roll-up of sub-categories). INCOME, soft-deleted rows
     * and other groups' rows are never counted; {@code plan_id} is ignored. A transaction without a category comes
     * back with a null category id.
     */
    @Query(value = "select t.category_id as categoryId, c.parent_id as parentId, sum(t.amount) as spent "
            + "from transactions t left join categories c on c.id = t.category_id "
            + "where t.group_id = :groupId and t.type = cast('EXPENSE' as txn_type) "
            + "and t.txn_date >= :start and t.txn_date <= :end and t.deleted_at is null "
            + "group by t.category_id, c.parent_id", nativeQuery = true)
    List<SpendRow> spentByCategory(@Param("groupId") UUID groupId, @Param("start") LocalDate start,
            @Param("end") LocalDate end);
}
