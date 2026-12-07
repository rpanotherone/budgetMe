package com.spenticals.transactions.repository;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.transactions.entity.Transaction;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.Query;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Repository;

/**
 * The read queries of the activity list and the summary. The WHERE clause is built from the filters that are present
 * (so the planner never sees "param is null or ..." and the partial indexes on live rows stay usable); every query
 * starts with {@code group_id = ? and deleted_at is null}. Three queries serve a list page: the page items (category,
 * parent category and creator fetched in the same statement), one grouped statement for the totals and counts of the
 * WHOLE filtered set, and one for the totals of the days that appear on the page.
 */
@Repository
public class TransactionQueries {

    /** Every filter is optional except the group. {@code likePattern} is already escaped with '!' (see validator). */
    public record Filter(UUID groupId, TransactionType type, Collection<UUID> categoryIds, LocalDate from, LocalDate to,
            String likePattern, BigDecimal minAmount, BigDecimal maxAmount, UUID createdBy) {

        public static Filter ofRange(UUID groupId, LocalDate from, LocalDate to) {
            return new Filter(groupId, null, null, from, to, null, null, null, null);
        }
    }

    public record TypeTotal(TransactionType type, long count, BigDecimal amount) {
    }

    public record DayTypeTotal(LocalDate date, TransactionType type, BigDecimal amount) {
    }

    public record CategoryTypeTotal(TransactionType type, UUID categoryId, long count, BigDecimal amount) {
    }

    @PersistenceContext
    private EntityManager em;

    private static final class Where {
        final StringBuilder sql = new StringBuilder("t.group.id = :groupId and t.deletedAt is null");
        final Map<String, Object> params = new LinkedHashMap<>();
    }

    private static Where where(Filter f) {
        Where w = new Where();
        w.params.put("groupId", f.groupId());
        if (f.type() != null) {
            w.sql.append(" and t.type = :type");
            w.params.put("type", f.type());
        }
        if (f.categoryIds() != null) {
            w.sql.append(" and t.category.id in :categoryIds");
            w.params.put("categoryIds", f.categoryIds());
        }
        if (f.from() != null) {
            w.sql.append(" and t.txnDate >= :from");
            w.params.put("from", f.from());
        }
        if (f.to() != null) {
            w.sql.append(" and t.txnDate <= :to");
            w.params.put("to", f.to());
        }
        if (f.likePattern() != null) {
            w.sql.append(" and lower(t.description) like :like escape '!'");
            w.params.put("like", f.likePattern());
        }
        if (f.minAmount() != null) {
            w.sql.append(" and t.amount >= :minAmount");
            w.params.put("minAmount", f.minAmount());
        }
        if (f.maxAmount() != null) {
            w.sql.append(" and t.amount <= :maxAmount");
            w.params.put("maxAmount", f.maxAmount());
        }
        if (f.createdBy() != null) {
            w.sql.append(" and t.user.id = :createdBy");
            w.params.put("createdBy", f.createdBy());
        }
        return w;
    }

    private static <T extends Query> T bind(T query, Map<String, Object> params) {
        params.forEach(query::setParameter);
        return query;
    }

    /** One page, newest date first, then id descending (a total order, so pages never overlap or skip). */
    public List<Transaction> page(Filter f, int page, int size) {
        Where w = where(f);
        var q = em.createQuery("select t from Transaction t left join fetch t.category c left join fetch c.parent "
                + "left join fetch t.user where " + w.sql + " order by t.txnDate desc, t.id desc", Transaction.class);
        bind(q, w.params);
        q.setFirstResult(page * size);
        q.setMaxResults(size);
        return q.getResultList();
    }

    /** Count and sum per type over the whole filtered set (one statement; absent types are simply missing). */
    public List<TypeTotal> totals(Filter f) {
        Where w = where(f);
        Query q = bind(em.createQuery("select t.type, count(t), sum(t.amount) from Transaction t where " + w.sql
                + " group by t.type"), w.params);
        List<TypeTotal> out = new ArrayList<>();
        for (Object row : q.getResultList()) {
            Object[] r = (Object[]) row;
            out.add(new TypeTotal((TransactionType) r[0], (Long) r[1], (BigDecimal) r[2]));
        }
        return out;
    }

    /** Sum per (date, type) of the filtered set for dates between {@code firstDay} and {@code lastDay}. */
    public List<DayTypeTotal> dayTotals(Filter f, LocalDate firstDay, LocalDate lastDay) {
        Where w = where(f);
        w.sql.append(" and t.txnDate >= :dayFirst and t.txnDate <= :dayLast");
        w.params.put("dayFirst", firstDay);
        w.params.put("dayLast", lastDay);
        Query q = bind(em.createQuery("select t.txnDate, t.type, sum(t.amount) from Transaction t where " + w.sql
                + " group by t.txnDate, t.type"), w.params);
        List<DayTypeTotal> out = new ArrayList<>();
        for (Object row : q.getResultList()) {
            Object[] r = (Object[]) row;
            out.add(new DayTypeTotal((LocalDate) r[0], (TransactionType) r[1], (BigDecimal) r[2]));
        }
        return out;
    }

    /** Count and sum per (type, category) of the filtered set; a row without category has a null category id. */
    public List<CategoryTypeTotal> byCategory(Filter f) {
        Where w = where(f);
        Query q = bind(em.createQuery("select t.type, t.category.id, count(t), sum(t.amount) from Transaction t where "
                + w.sql + " group by t.type, t.category.id"), w.params);
        List<CategoryTypeTotal> out = new ArrayList<>();
        for (Object row : q.getResultList()) {
            Object[] r = (Object[]) row;
            out.add(new CategoryTypeTotal((TransactionType) r[0], (UUID) r[1], (Long) r[2], (BigDecimal) r[3]));
        }
        return out;
    }
}
