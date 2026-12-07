package com.spenticals.categories.entity;

import com.spenticals.common.entity.UuidEntity;
import com.spenticals.groups.entity.Group;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

/**
 * What one group changed on a category without touching the shared row: a display name, icon and colour override (only
 * used for SYSTEM categories; a custom category simply edits its own row) and whether the group hides it.
 * Unique per (group, category). A null field means "no override, use the category's own value".
 */
@Entity
@Table(name = "category_group_settings")
public class CategoryGroupSetting extends UuidEntity {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "group_id", nullable = false)
    private Group group;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "category_id", nullable = false)
    private Category category;

    @Column(name = "display_name", length = 100)
    private String displayName;

    @Column(length = 50)
    private String icon;

    @Column(length = 7)
    private String color;

    @Column(nullable = false)
    private boolean hidden;

    public Group getGroup() {
        return group;
    }

    public void setGroup(Group group) {
        this.group = group;
    }

    public Category getCategory() {
        return category;
    }

    public void setCategory(Category category) {
        this.category = category;
    }

    public String getDisplayName() {
        return displayName;
    }

    public void setDisplayName(String displayName) {
        this.displayName = displayName;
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

    public boolean isHidden() {
        return hidden;
    }

    public void setHidden(boolean hidden) {
        this.hidden = hidden;
    }

    /** True when the row carries nothing any more (no override, not hidden) and can be deleted. */
    public boolean isEmpty() {
        return displayName == null && icon == null && color == null && !hidden;
    }
}
