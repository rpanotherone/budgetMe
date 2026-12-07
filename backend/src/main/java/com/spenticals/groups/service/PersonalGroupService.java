package com.spenticals.groups.service;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.repository.GroupRepository;
import com.spenticals.users.entity.User;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Creates the PERSONAL group every user owns (called from registration, in the registration transaction). */
@Service
public class PersonalGroupService {

    public static final String DEFAULT_NAME = "Personal";
    private static final Logger log = LoggerFactory.getLogger(PersonalGroupService.class);

    private final GroupRepository groupRepository;
    private final GroupMemberRepository memberRepository;
    private final InviteCodeGenerator inviteCodeGenerator;

    public PersonalGroupService(GroupRepository groupRepository, GroupMemberRepository memberRepository,
            InviteCodeGenerator inviteCodeGenerator) {
        this.groupRepository = groupRepository;
        this.memberRepository = memberRepository;
        this.inviteCodeGenerator = inviteCodeGenerator;
    }

    /**
     * The user must already be persisted (flushed). Joins the caller's transaction, so a failure here rolls the
     * registration back; the database allows only one active PERSONAL group per owner.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public Group createFor(User user) {
        Group group = new Group();
        group.setName(DEFAULT_NAME);
        group.setType(GroupType.PERSONAL);
        group.setOwner(user);
        group.setInviteCode(inviteCodeGenerator.generateUnused());
        Group saved = groupRepository.saveAndFlush(group);

        GroupMember admin = new GroupMember();
        admin.setGroup(saved);
        admin.setUser(user);
        admin.setRole(MemberRole.ADMIN);
        memberRepository.saveAndFlush(admin);
        log.info("group.personal.created groupId={} ownerId={}", saved.getId(), user.getId());
        return saved;
    }
}
