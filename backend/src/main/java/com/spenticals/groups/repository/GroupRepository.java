package com.spenticals.groups.repository;

import com.spenticals.common.enums.GroupType;
import com.spenticals.groups.entity.Group;
import jakarta.persistence.LockModeType;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Deliberately NOT a JpaRepository: there is no findById/findAll, so a group can only be loaded through a query that
 * ties it to a member (tenant isolation) or through the invite code (the capability itself).
 */
public interface GroupRepository extends Repository<Group, UUID> {

    <S extends Group> S saveAndFlush(S group);

    boolean existsByInviteCode(String inviteCode);

    /**
     * The active group, locked FOR UPDATE, only when {@code userId} is a member. Serialises membership changes,
     * role changes, invite rotation and deletion of one group (see GroupAccessService).
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select g from Group g where g.id = :groupId and g.deletedAt is null "
            + "and exists (select 1 from GroupMember m where m.group = g and m.user.id = :userId)")
    Optional<Group> lockActiveForMember(@Param("groupId") UUID groupId, @Param("userId") UUID userId);

    /** Join by code: the active group of a type other than {@code excluded} with this code, locked FOR UPDATE. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select g from Group g where g.inviteCode = :code and g.deletedAt is null and g.type <> :excluded")
    Optional<Group> lockJoinableByInviteCode(@Param("code") String code, @Param("excluded") GroupType excluded);
}
