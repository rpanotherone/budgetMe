package com.spenticals.transactions.repository;

import com.spenticals.transactions.entity.Transaction;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Deliberately NOT a JpaRepository (same rule as groups, categories and plans): no findById/findAll, so a transaction
 * can only be loaded through a query that names the group the caller was authorised for. A transaction id of another
 * group, or of a soft-deleted row, is simply "not found".
 */
public interface TransactionRepository extends Repository<Transaction, UUID> {

    <S extends Transaction> S saveAndFlush(S transaction);

    /** A live (not soft-deleted) transaction of the group with category, parent category and creator fetched. */
    @Query("select t from Transaction t left join fetch t.category c left join fetch c.parent "
            + "left join fetch t.user where t.group.id = :groupId and t.id = :id and t.deletedAt is null")
    Optional<Transaction> findInGroup(@Param("groupId") UUID groupId, @Param("id") UUID id);
}
