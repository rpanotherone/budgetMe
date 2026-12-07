package com.spenticals.categories.entity;

import com.spenticals.common.entity.UuidEntity;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.groups.entity.Group;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.OffsetDateTime;
import org.hibernate.annotations.JdbcType;
import org.hibernate.dialect.PostgreSQLEnumJdbcType;

/**
 * A category of money entries. {@code group == null} means a shared SYSTEM default (seeded by migration V4, visible to
 * every group, changed per group only through {@link CategoryGroupSetting}); otherwise it is a custom category owned
 * by that group. The tree is exactly two levels deep (parent, child).
 */
@Entity
@Table(name = "categories")
public class Category extends UuidEntity {

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "group_id")
    private Group group;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "parent_id")
    private Category parent;

    @Column(nullable = false, length = 100)
    private String name;

    @Column(length = 50)
    private String icon;

    @Column(length = 7)
    private String color;

    @Column(name = "is_system")
    private boolean system;

    /** INCOME or EXPENSE (income and expense share this one model). A child has the type of its parent. */
    @Enumerated(EnumType.STRING)
    @JdbcType(PostgreSQLEnumJdbcType.class)
    @Column(nullable = false, columnDefinition = "txn_type")
    private TransactionType type = TransactionType.EXPENSE;

    /** Stable display order of the system defaults (custom categories are listed alphabetically). */
    @Column(name = "sort_order", nullable = false)
    private int sortOrder;

    /** Soft archive marker of a custom category: archived categories vanish from pickers, old data still resolves. */
    @Column(name = "archived_at")
    private OffsetDateTime archivedAt;

    public Group getGroup() {
        return group;
    }

    public void setGroup(Group group) {
        this.group = group;
    }

    public Category getParent() {
        return parent;
    }

    public void setParent(Category parent) {
        this.parent = parent;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getIcon() {
        return icon;
    }

    public void setIcon(String icon) {
        this.icon = icon;
    }

    public String getColor() {
        return color;
    }

    public void setColor(String color) {
        this.color = color;
    }

    public boolean isSystem() {
        return system;
    }

    public void setSystem(boolean system) {
        this.system = system;
    }

    public TransactionType getType() {
        return type;
    }

    public void setType(TransactionType type) {
        this.type = type;
    }

    public int getSortOrder() {
        return sortOrder;
    }

    public void setSortOrder(int sortOrder) {
        this.sortOrder = sortOrder;
    }

    public OffsetDateTime getArchivedAt() {
        return archivedAt;
    }

    public void setArchivedAt(OffsetDateTime archivedAt) {
        this.archivedAt = archivedAt;
    }

    public boolean isArchived() {
        return archivedAt != null;
    }
}
