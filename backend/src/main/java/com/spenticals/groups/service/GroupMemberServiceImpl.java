package com.spenticals.groups.service;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.dto.ChangeMemberRoleRequest;
import com.spenticals.groups.dto.MemberResponse;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.mapper.GroupMapper;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.validator.GroupValidator;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Race safety: every operation that can remove or demote an ADMIN first locks the group row
 * ({@code GroupAccessService.requireRoleForUpdate}), then counts the admins, then writes, all in one transaction.
 * Two admins acting at the same moment are therefore serialised: the second one sees the first one's result and gets
 * the 409 instead of leaving the group without an admin. A deferred database trigger is the last safety net.
 */
@Service
public class GroupMemberServiceImpl implements GroupMemberService {

    public static final String LAST_ADMIN_MESSAGE =
            "A group must keep at least one admin. Make another member an admin first, or delete the group.";
    public static final String PERSONAL_MEMBERS_MESSAGE = "The members of a personal group cannot be changed";
    public static final String MEMBER_NOT_FOUND_MESSAGE = "Member not found";

    private static final Logger log = LoggerFactory.getLogger(GroupMemberServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final GroupMemberRepository memberRepository;
    private final GroupValidator validator;
    private final GroupMapper mapper;

    /** Optional (setter-injected so unit tests that construct the service directly keep working). */
    private com.spenticals.audit.service.SecurityAuditService audit;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setAudit(com.spenticals.audit.service.SecurityAuditService audit) {
        this.audit = audit;
    }

    public GroupMemberServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            GroupMemberRepository memberRepository, GroupValidator validator, GroupMapper mapper) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.memberRepository = memberRepository;
        this.validator = validator;
        this.mapper = mapper;
    }

    @Override
    @Transactional(readOnly = true)
    public List<MemberResponse> list(Principal principal, UUID groupId) {
        User user = currentUserService.requireActiveUser(principal);
        GroupAccess access = accessService.requireMember(groupId, user);
        boolean includeEmail = access.role() == MemberRole.ADMIN;
        return memberRepository.findAllVisibleTo(groupId, user.getId()).stream()
                .map(m -> mapper.toMember(m, includeEmail)).toList();
    }

    @Override
    @Transactional
    public MemberResponse changeRole(Principal principal, UUID groupId, UUID targetUserId,
            ChangeMemberRoleRequest request) {
        User user = currentUserService.requireActiveUser(principal);
        MemberRole newRole = validator.parseRole(request.role()); // 400 for an unknown role
        GroupAccess access = accessService.requireRoleForUpdate(groupId, user, MemberRole.ADMIN);
        requireNotPersonal(access.group());
        GroupMember target = memberRepository.findInGroupWithUser(groupId, targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException(MEMBER_NOT_FOUND_MESSAGE));
        if (target.getRole() != newRole) {
            if (target.getRole() == MemberRole.ADMIN && isLastAdmin(groupId)) {
                throw new ConflictException(LAST_ADMIN_MESSAGE);
            }
            target.setRole(newRole);
            memberRepository.saveAndFlush(target);
            log.info("group.member.role_changed groupId={} actorId={} targetId={} role={}", groupId, user.getId(),
                    targetUserId, newRole);
            if (audit != null) {
                audit.success(com.spenticals.audit.service.SecurityAuditService.GROUP_ROLE_CHANGE, user.getId(), groupId,
                        targetUserId, null);
            }
        }
        return mapper.toMember(target, true);
    }

    @Override
    @Transactional
    public void remove(Principal principal, UUID groupId, UUID targetUserId) {
        User user = currentUserService.requireActiveUser(principal);
        boolean self = user.getId().equals(targetUserId);
        GroupAccess access = self
                ? accessService.requireMemberForUpdate(groupId, user)
                : accessService.requireRoleForUpdate(groupId, user, MemberRole.ADMIN);
        requireNotPersonal(access.group());
        GroupMember target = self
                ? access.membership()
                : memberRepository.findInGroupWithUser(groupId, targetUserId)
                        .orElseThrow(() -> new ResourceNotFoundException(MEMBER_NOT_FOUND_MESSAGE));
        if (target.getRole() == MemberRole.ADMIN && isLastAdmin(groupId)) {
            throw new ConflictException(LAST_ADMIN_MESSAGE);
        }
        memberRepository.delete(target);
        log.info("group.member.{} groupId={} actorId={} targetId={}", self ? "left" : "removed", groupId, user.getId(),
                targetUserId);
        if (audit != null) {
            audit.success(self ? com.spenticals.audit.service.SecurityAuditService.GROUP_LEAVE
                    : com.spenticals.audit.service.SecurityAuditService.GROUP_MEMBER_REMOVED,
                    user.getId(), groupId, targetUserId, null);
        }
    }

    @Override
    @Transactional
    public void leave(Principal principal, UUID groupId) {
        User user = currentUserService.requireActiveUser(principal);
        remove(principal, groupId, user.getId());
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public GroupMember addMember(Group group, User user, MemberRole role, User invitedBy) {
        requireNotPersonal(group);
        GroupMember member = new GroupMember();
        member.setGroup(group);
        member.setUser(user);
        member.setRole(role);
        member.setInvitedBy(invitedBy);
        GroupMember saved = memberRepository.saveAndFlush(member);
        log.info("group.member.added groupId={} userId={} role={}", group.getId(), user.getId(), role);
        return saved;
    }

    private boolean isLastAdmin(UUID groupId) {
        return memberRepository.countByGroupIdAndRole(groupId, MemberRole.ADMIN) <= 1;
    }

    private static void requireNotPersonal(Group group) {
        if (group.getType() == GroupType.PERSONAL) {
            throw new ConflictException(PERSONAL_MEMBERS_MESSAGE);
        }
    }
}
