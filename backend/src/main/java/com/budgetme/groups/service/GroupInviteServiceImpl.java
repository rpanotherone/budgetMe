package com.budgetme.groups.service;

import com.budgetme.common.enums.GroupType;
import com.budgetme.common.enums.MemberRole;
import com.budgetme.common.exception.ConflictException;
import com.budgetme.common.exception.ResourceNotFoundException;
import com.budgetme.groups.dto.InviteCodeResponse;
import com.budgetme.groups.dto.JoinGroupRequest;
import com.budgetme.groups.dto.JoinResult;
import com.budgetme.groups.entity.Group;
import com.budgetme.groups.entity.GroupMember;
import com.budgetme.groups.mapper.GroupMapper;
import com.budgetme.groups.repository.GroupMemberRepository;
import com.budgetme.groups.repository.GroupRepository;
import com.budgetme.groups.validator.GroupValidator;
import com.budgetme.users.entity.User;
import com.budgetme.users.service.CurrentUserService;
import java.security.Principal;
import java.time.OffsetDateTime;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class GroupInviteServiceImpl implements GroupInviteService {

    public static final String PERSONAL_INVITE_MESSAGE = "A personal group has no invite code";

    private static final Logger log = LoggerFactory.getLogger(GroupInviteServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final GroupMemberService memberService;
    private final GroupRepository groupRepository;
    private final GroupMemberRepository memberRepository;
    private final InviteCodeGenerator inviteCodeGenerator;
    private final GroupJoinThrottle joinThrottle;
    private final GroupValidator validator;
    private final GroupMapper mapper;

    /** Optional (setter-injected so unit tests that construct the service directly keep working). */
    private com.budgetme.audit.service.SecurityAuditService audit;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setAudit(com.budgetme.audit.service.SecurityAuditService audit) {
        this.audit = audit;
    }

    public GroupInviteServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            GroupMemberService memberService, GroupRepository groupRepository, GroupMemberRepository memberRepository,
            InviteCodeGenerator inviteCodeGenerator, GroupJoinThrottle joinThrottle, GroupValidator validator,
            GroupMapper mapper) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.memberService = memberService;
        this.groupRepository = groupRepository;
        this.memberRepository = memberRepository;
        this.inviteCodeGenerator = inviteCodeGenerator;
        this.joinThrottle = joinThrottle;
        this.validator = validator;
        this.mapper = mapper;
    }

    @Override
    @Transactional
    public JoinResult joinByCode(Principal principal, JoinGroupRequest request, String clientIp) {
        User user = currentUserService.requireActiveUser(principal);
        joinThrottle.begin(user.getId(), clientIp); // every attempt counts, before any lookup
        String code = validator.normalizeInviteCode(request.inviteCode());
        // Locks the group row: concurrent joins of the same user (or a rotate/delete) are serialised.
        Group group = groupRepository.lockJoinableByInviteCode(code, GroupType.PERSONAL)
                .orElseThrow(() -> new ResourceNotFoundException(GroupValidator.INVITE_INVALID_MESSAGE));

        Optional<GroupMember> existing = memberRepository.findActiveMembership(group.getId(), user.getId());
        if (existing.isPresent()) {
            long count = memberRepository.countByGroupId(group.getId());
            return new JoinResult(mapper.toResponse(group, existing.get().getRole(), count), false);
        }
        GroupMember member = memberService.addMember(group, user, MemberRole.VIEWER, null);
        long count = memberRepository.countByGroupId(group.getId());
        log.info("group.joined groupId={} userId={}", group.getId(), user.getId());
        if (audit != null) {
            audit.success(com.budgetme.audit.service.SecurityAuditService.GROUP_JOIN, user.getId(), group.getId(), null,
                    clientIp);
        }
        return new JoinResult(mapper.toResponse(group, member.getRole(), count), true);
    }

    @Override
    @Transactional
    public InviteCodeResponse rotate(Principal principal, UUID groupId) {
        User user = currentUserService.requireActiveUser(principal);
        GroupAccess access = accessService.requireRoleForUpdate(groupId, user, MemberRole.ADMIN);
        Group group = access.group();
        if (group.getType() == GroupType.PERSONAL) {
            throw new ConflictException(PERSONAL_INVITE_MESSAGE);
        }
        group.setInviteCode(inviteCodeGenerator.generateUnused());
        group.setInviteCodeRotatedAt(OffsetDateTime.now());
        Group saved = groupRepository.saveAndFlush(group);
        log.info("group.invite.rotated groupId={} actorId={}", groupId, user.getId());
        return new InviteCodeResponse(saved.getInviteCode(), saved.getInviteCodeRotatedAt());
    }
}
