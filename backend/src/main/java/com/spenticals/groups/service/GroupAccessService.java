package com.spenticals.groups.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.repository.GroupRepository;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * THE tenancy check of Spenticals. Every module that touches group data (categories, plans, transactions, ...) calls
 * one of these first, with the group id taken from the request and the authenticated user:
 * <ul>
 *   <li>{@code requireMember}: any role (reads);</li>
 *   <li>{@code requireRole(.., EDITOR)}: create/edit data inside the group;</li>
 *   <li>{@code requireRole(.., ADMIN)}: manage the group.</li>
 * </ul>
 * A caller who is not a member of an ACTIVE group (unknown id, someone else's group, archived group) always gets the
 * same 404 "Group not found", so the existence of a group is never revealed. A member whose role is too low gets 403.
 * The {@code ...ForUpdate} variants also lock the group row (SELECT ... FOR UPDATE) and must run in a transaction:
 * use them for anything that changes memberships, so two admins can never race the group to zero admins.
 */
@Service
public class GroupAccessService {

    public static final String NOT_FOUND_MESSAGE = "Group not found";
    public static final String FORBIDDEN_MESSAGE = "You do not have permission to do this in this group";

    private final GroupRepository groupRepository;
    private final GroupMemberRepository memberRepository;
    private final CurrentUserService currentUserService;

    public GroupAccessService(GroupRepository groupRepository, GroupMemberRepository memberRepository,
            CurrentUserService currentUserService) {
        this.groupRepository = groupRepository;
        this.memberRepository = memberRepository;
        this.currentUserService = currentUserService;
    }

    @Transactional(readOnly = true)
    public GroupAccess requireMember(UUID groupId, User user) {
        GroupMember membership = memberRepository.findActiveMembership(groupId, user.getId())
                .orElseThrow(GroupAccessService::notFound);
        return new GroupAccess(membership.getGroup(), membership, user);
    }

    @Transactional(readOnly = true)
    public GroupAccess requireMember(UUID groupId, Principal principal) {
        return requireMember(groupId, currentUserService.requireActiveUser(principal));
    }

    @Transactional(readOnly = true)
    public GroupAccess requireRole(UUID groupId, User user, MemberRole minimumRole) {
        return checkRole(requireMember(groupId, user), minimumRole);
    }

    @Transactional(readOnly = true)
    public GroupAccess requireRole(UUID groupId, Principal principal, MemberRole minimumRole) {
        return requireRole(groupId, currentUserService.requireActiveUser(principal), minimumRole);
    }

    /** Like {@link #requireMember} but locks the group row first; needs an active transaction. */
    @Transactional(propagation = Propagation.MANDATORY)
    public GroupAccess requireMemberForUpdate(UUID groupId, User user) {
        Group group = groupRepository.lockActiveForMember(groupId, user.getId())
                .orElseThrow(GroupAccessService::notFound);
        // Re-read AFTER the lock: membership may have been removed by a transaction that held the lock before us.
        GroupMember membership = memberRepository.findActiveMembership(groupId, user.getId())
                .orElseThrow(GroupAccessService::notFound);
        return new GroupAccess(group, membership, user);
    }

    /** Like {@link #requireRole} but locks the group row first; needs an active transaction. */
    @Transactional(propagation = Propagation.MANDATORY)
    public GroupAccess requireRoleForUpdate(UUID groupId, User user, MemberRole minimumRole) {
        return checkRole(requireMemberForUpdate(groupId, user), minimumRole);
    }

    private static GroupAccess checkRole(GroupAccess access, MemberRole minimumRole) {
        if (!access.role().isAtLeast(minimumRole)) {
            throw new ForbiddenException(FORBIDDEN_MESSAGE);
        }
        return access;
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException(NOT_FOUND_MESSAGE);
    }
}
