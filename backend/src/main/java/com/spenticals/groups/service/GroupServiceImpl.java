package com.spenticals.groups.service;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.groups.dto.CreateGroupRequest;
import com.spenticals.groups.dto.GroupResponse;
import com.spenticals.groups.dto.GroupSummaryResponse;
import com.spenticals.groups.dto.UpdateGroupRequest;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.mapper.GroupMapper;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.repository.GroupRepository;
import com.spenticals.groups.validator.GroupValidator;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class GroupServiceImpl implements GroupService {

    public static final String PERSONAL_CREATE_MESSAGE = "A personal group is created automatically and cannot be created manually";
    public static final String PERSONAL_DELETE_MESSAGE = "A personal group cannot be deleted";
    public static final String NOTHING_TO_UPDATE_MESSAGE = "Provide a name or settings to update";

    private static final Logger log = LoggerFactory.getLogger(GroupServiceImpl.class);

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final GroupRepository groupRepository;
    private final GroupMemberRepository memberRepository;
    private final InviteCodeGenerator inviteCodeGenerator;
    private final GroupValidator validator;
    private final GroupMapper mapper;

    /** Optional (setter-injected so unit tests that construct the service directly keep working). */
    private com.spenticals.audit.service.SecurityAuditService audit;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setAudit(com.spenticals.audit.service.SecurityAuditService audit) {
        this.audit = audit;
    }

    public GroupServiceImpl(CurrentUserService currentUserService, GroupAccessService accessService,
            GroupRepository groupRepository, GroupMemberRepository memberRepository,
            InviteCodeGenerator inviteCodeGenerator, GroupValidator validator, GroupMapper mapper) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.groupRepository = groupRepository;
        this.memberRepository = memberRepository;
        this.inviteCodeGenerator = inviteCodeGenerator;
        this.validator = validator;
        this.mapper = mapper;
    }

    @Override
    @Transactional
    public GroupResponse create(Principal principal, CreateGroupRequest request) {
        User user = currentUserService.requireActiveUser(principal);
        if (request.type() == GroupType.PERSONAL) {
            throw new BadRequestException(PERSONAL_CREATE_MESSAGE);
        }
        String name = validator.normalizeName(request.name()); // 400 before anything is written

        Group group = new Group();
        group.setName(name);
        group.setType(request.type());
        group.setOwner(user);
        group.setInviteCode(inviteCodeGenerator.generateUnused());
        Group saved = groupRepository.saveAndFlush(group);

        GroupMember admin = new GroupMember();
        admin.setGroup(saved);
        admin.setUser(user);
        admin.setRole(MemberRole.ADMIN);
        memberRepository.saveAndFlush(admin);
        log.info("group.created groupId={} type={} actorId={}", saved.getId(), saved.getType(), user.getId());
        return mapper.toResponse(saved, MemberRole.ADMIN, 1);
    }

    @Override
    @Transactional(readOnly = true)
    public List<GroupSummaryResponse> listMine(Principal principal) {
        User user = currentUserService.requireActiveUser(principal);
        return memberRepository.findSummariesForUser(user.getId()).stream().map(mapper::toSummary).toList();
    }

    @Override
    @Transactional(readOnly = true)
    public GroupResponse get(Principal principal, UUID groupId) {
        User user = currentUserService.requireActiveUser(principal);
        GroupAccess access = accessService.requireMember(groupId, user);
        return mapper.toResponse(access.group(), access.role(), memberRepository.countByGroupId(groupId));
    }

    @Override
    @Transactional
    public GroupResponse update(Principal principal, UUID groupId, UpdateGroupRequest request) {
        User user = currentUserService.requireActiveUser(principal);
        if (request.name() == null && request.settings() == null) {
            throw new BadRequestException(NOTHING_TO_UPDATE_MESSAGE);
        }
        GroupAccess access = accessService.requireRoleForUpdate(groupId, user, MemberRole.ADMIN);
        Group group = access.group();
        if (request.name() != null) {
            group.setName(validator.normalizeName(request.name()));
        }
        if (request.settings() != null) {
            group.setSettingsJson(validator.validateSettings(request.settings()));
        }
        Group saved = groupRepository.saveAndFlush(group);
        log.info("group.updated groupId={} actorId={}", groupId, user.getId());
        return mapper.toResponse(saved, access.role(), memberRepository.countByGroupId(groupId));
    }

    @Override
    @Transactional
    public void delete(Principal principal, UUID groupId) {
        User user = currentUserService.requireActiveUser(principal);
        GroupAccess access = accessService.requireRoleForUpdate(groupId, user, MemberRole.ADMIN);
        Group group = access.group();
        if (group.getType() == GroupType.PERSONAL) {
            throw new ConflictException(PERSONAL_DELETE_MESSAGE);
        }
        group.setDeletedAt(OffsetDateTime.now());
        groupRepository.saveAndFlush(group);
        log.info("group.deleted groupId={} actorId={}", groupId, user.getId());
        if (audit != null) {
            audit.success(com.spenticals.audit.service.SecurityAuditService.GROUP_DELETE, user.getId(), groupId, null, null);
        }
    }
}
