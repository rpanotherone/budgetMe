package com.spenticals.groups.repository;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.groups.entity.GroupMember;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/** Like GroupRepository, no findById/findAll: every read is scoped by group and/or user. */
public interface GroupMemberRepository extends Repository<GroupMember, UUID> {

    <S extends GroupMember> S saveAndFlush(S member);

    void delete(GroupMember member);

    /** The caller's membership in an ACTIVE group (archived groups never match), with the group fetched. */
    @Query("select m from GroupMember m join fetch m.group g "
            + "where g.id = :groupId and m.user.id = :userId and g.deletedAt is null")
    Optional<GroupMember> findActiveMembership(@Param("groupId") UUID groupId, @Param("userId") UUID userId);

    /** A member of a group the caller has ALREADY been authorised for (GroupAccessService), user fetched. */
    @Query("select m from GroupMember m join fetch m.user where m.group.id = :groupId and m.user.id = :userId")
    Optional<GroupMember> findInGroupWithUser(@Param("groupId") UUID groupId, @Param("userId") UUID userId);

    long countByGroupId(UUID groupId);

    long countByGroupIdAndRole(UUID groupId, MemberRole role);

    /** All members of an active group, only if {@code viewerId} is one of them; users fetched (no N+1). */
    @Query("select m from GroupMember m join fetch m.user "
            + "where m.group.id = :groupId and m.group.deletedAt is null "
            + "and exists (select 1 from GroupMember me where me.group.id = :groupId and me.user.id = :viewerId) "
            + "order by m.joinedAt, m.id")
    List<GroupMember> findAllVisibleTo(@Param("groupId") UUID groupId, @Param("viewerId") UUID viewerId);

    /** My active groups with my role and the member count: one query, no N+1. PERSONAL first, then by name. */
    @Query("select new com.spenticals.groups.repository.GroupSummaryRow(g.id, g.name, g.type, o.id, m.role, "
            + "(select count(x) from GroupMember x where x.group = g)) "
            + "from GroupMember m join m.group g left join g.owner o "
            + "where m.user.id = :userId and g.deletedAt is null order by g.type, g.name, g.id")
    List<GroupSummaryRow> findSummariesForUser(@Param("userId") UUID userId);
}
