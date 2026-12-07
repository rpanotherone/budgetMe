package com.spenticals.groups.entity;

import com.spenticals.common.entity.UuidEntity;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.PlanType;
import com.spenticals.users.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.OffsetDateTime;
import java.util.Map;
import org.hibernate.annotations.JdbcType;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.dialect.PostgreSQLEnumJdbcType;
import org.hibernate.type.SqlTypes;

@Entity
@Table(name = "groups")
public class Group extends UuidEntity {

    @Column(nullable = false, length = 100)
    private String name;

    @Enumerated(EnumType.STRING)
    @JdbcType(PostgreSQLEnumJdbcType.class)
    @Column(nullable = false, columnDefinition = "group_type")
    private GroupType type;

    @Column(name = "invite_code", nullable = false, unique = true, length = 20)
    private String inviteCode;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "owner_id")
    private User owner;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "settings_json", columnDefinition = "jsonb")
    private Map<String, Object> settingsJson;

    @Enumerated(EnumType.STRING)
    @JdbcType(PostgreSQLEnumJdbcType.class)
    @Column(name = "plan_type", columnDefinition = "plan_type")
    private PlanType planType = PlanType.FREE;

    /** Soft delete marker: a group with a value here is archived (invisible and inaccessible through the API). */
    @Column(name = "deleted_at")
    private OffsetDateTime deletedAt;

    @Column(name = "invite_code_rotated_at")
    private OffsetDateTime inviteCodeRotatedAt;

    public OffsetDateTime getDeletedAt() {
        return deletedAt;
    }

    public void setDeletedAt(OffsetDateTime deletedAt) {
        this.deletedAt = deletedAt;
    }

    public OffsetDateTime getInviteCodeRotatedAt() {
        return inviteCodeRotatedAt;
    }

    public void setInviteCodeRotatedAt(OffsetDateTime inviteCodeRotatedAt) {
        this.inviteCodeRotatedAt = inviteCodeRotatedAt;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public GroupType getType() {
        return type;
    }

    public void setType(GroupType type) {
        this.type = type;
    }

    public String getInviteCode() {
        return inviteCode;
    }

    public void setInviteCode(String inviteCode) {
        this.inviteCode = inviteCode;
    }

    public User getOwner() {
        return owner;
    }

    public void setOwner(User owner) {
        this.owner = owner;
    }

    public Map<String, Object> getSettingsJson() {
        return settingsJson;
    }

    public void setSettingsJson(Map<String, Object> settingsJson) {
        this.settingsJson = settingsJson;
    }

    public PlanType getPlanType() {
        return planType;
    }

    public void setPlanType(PlanType planType) {
        this.planType = planType;
    }
}
