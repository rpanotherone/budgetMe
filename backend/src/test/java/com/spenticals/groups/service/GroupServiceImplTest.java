package com.spenticals.groups.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.dto.CreateGroupRequest;
import com.spenticals.groups.dto.GroupResponse;
import com.spenticals.groups.dto.UpdateGroupRequest;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.mapper.GroupMapper;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.repository.GroupRepository;
import com.spenticals.groups.repository.GroupSummaryRow;
import com.spenticals.groups.validator.GroupValidator;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class GroupServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private GroupRepository groupRepository;
    @Mock
    private GroupMemberRepository memberRepository;
    @Mock
    private InviteCodeGenerator inviteCodeGenerator;

    private GroupServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private User user;

    @BeforeEach
    void setUp() {
        service = new GroupServiceImpl(currentUserService, accessService, groupRepository, memberRepository,
                inviteCodeGenerator, new GroupValidator(), new GroupMapper());
        user = new User();
        user.setId(UUID.randomUUID());
        user.setEmail("user@example.com");
        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        lenient().when(groupRepository.saveAndFlush(any(Group.class))).thenAnswer(i -> {
            Group g = i.getArgument(0);
            if (g.getId() == null) {
                g.setId(UUID.randomUUID());
            }
            return g;
        });
    }

    private Group group(GroupType type) {
        Group g = new Group();
        g.setId(UUID.randomUUID());
        g.setName("Home");
        g.setType(type);
        g.setInviteCode("ABCDEFGHJKMN");
        g.setOwner(user);
        return g;
    }

    private GroupAccess access(Group g, MemberRole role) {
        GroupMember m = new GroupMember();
        m.setGroup(g);
        m.setUser(user);
        m.setRole(role);
        return new GroupAccess(g, m, user);
    }

    @Test
    void createMakesTheCreatorOwnerAndAdminAndNormalisesTheName() {
        when(inviteCodeGenerator.generateUnused()).thenReturn("CODE23456789");

        GroupResponse r = service.create(principal, new CreateGroupRequest("  Our  home  ", GroupType.FAMILY));

        ArgumentCaptor<Group> group = ArgumentCaptor.forClass(Group.class);
        verify(groupRepository).saveAndFlush(group.capture());
        assertThat(group.getValue().getName()).isEqualTo("Our  home");
        assertThat(group.getValue().getType()).isEqualTo(GroupType.FAMILY);
        assertThat(group.getValue().getOwner()).isSameAs(user);
        assertThat(group.getValue().getInviteCode()).isEqualTo("CODE23456789");
        ArgumentCaptor<GroupMember> member = ArgumentCaptor.forClass(GroupMember.class);
        verify(memberRepository).saveAndFlush(member.capture());
        assertThat(member.getValue().getRole()).isEqualTo(MemberRole.ADMIN);
        assertThat(member.getValue().getUser()).isSameAs(user);
        assertThat(member.getValue().getGroup()).isSameAs(group.getValue());
        assertThat(r.myRole()).isEqualTo(MemberRole.ADMIN);
        assertThat(r.memberCount()).isEqualTo(1);
        assertThat(r.inviteCode()).isEqualTo("CODE23456789"); // the admin sees the code
        assertThat(r.ownerId()).isEqualTo(user.getId());
    }

    @Test
    void createBusinessGroupIsAllowed() {
        when(inviteCodeGenerator.generateUnused()).thenReturn("CODE23456789");
        assertThat(service.create(principal, new CreateGroupRequest("Shop", GroupType.BUSINESS)).type())
                .isEqualTo(GroupType.BUSINESS);
    }

    @Test
    void createRefusesPersonalAndWritesNothing() {
        assertThatThrownBy(() -> service.create(principal, new CreateGroupRequest("Mine", GroupType.PERSONAL)))
                .isInstanceOf(BadRequestException.class).hasMessageContaining("automatically");
        verify(groupRepository, never()).saveAndFlush(any(Group.class));
        verify(memberRepository, never()).saveAndFlush(any(GroupMember.class));
    }

    @Test
    void createRejectsBadNamesBeforeWritingAnything() {
        for (String bad : new String[] {"", "   ", "​", "a".repeat(101), "bad\u0000name", "two\nlines"}) {
            assertThatThrownBy(() -> service.create(principal, new CreateGroupRequest(bad, GroupType.FAMILY)))
                    .as("name %s", bad.length()).isInstanceOf(BadRequestException.class);
        }
        verify(groupRepository, never()).saveAndFlush(any(Group.class));
    }

    @Test
    void listMineReturnsTheSummariesOfTheCaller() {
        UUID id = UUID.randomUUID();
        when(memberRepository.findSummariesForUser(user.getId())).thenReturn(
                List.of(new GroupSummaryRow(id, "Personal", GroupType.PERSONAL, user.getId(), MemberRole.ADMIN, 1)));

        var list = service.listMine(principal);

        assertThat(list).hasSize(1);
        assertThat(list.get(0).id()).isEqualTo(id);
        assertThat(list.get(0).myRole()).isEqualTo(MemberRole.ADMIN);
        assertThat(list.get(0).memberCount()).isEqualTo(1);
    }

    @Test
    void getUsesTheMembershipCheckAndHidesTheCodeFromNonAdmins() {
        Group g = group(GroupType.FAMILY);
        when(accessService.requireMember(g.getId(), user)).thenReturn(access(g, MemberRole.EDITOR));
        when(memberRepository.countByGroupId(g.getId())).thenReturn(3L);

        GroupResponse r = service.get(principal, g.getId());

        assertThat(r.myRole()).isEqualTo(MemberRole.EDITOR);
        assertThat(r.memberCount()).isEqualTo(3);
        assertThat(r.inviteCode()).isNull();
    }

    @Test
    void getNeverShowsACodeForAPersonalGroup() {
        Group g = group(GroupType.PERSONAL);
        when(accessService.requireMember(g.getId(), user)).thenReturn(access(g, MemberRole.ADMIN));
        when(memberRepository.countByGroupId(g.getId())).thenReturn(1L);
        assertThat(service.get(principal, g.getId()).inviteCode()).isNull();
    }

    @Test
    void getOfAForeignGroupIs404() {
        UUID id = UUID.randomUUID();
        when(accessService.requireMember(id, user)).thenThrow(new ResourceNotFoundException("Group not found"));
        assertThatThrownBy(() -> service.get(principal, id)).isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void updateNeedsAdminRenamesAndReplacesSettings() {
        Group g = group(GroupType.FAMILY);
        when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenReturn(access(g, MemberRole.ADMIN));
        when(memberRepository.countByGroupId(g.getId())).thenReturn(2L);

        GroupResponse r = service.update(principal, g.getId(), new UpdateGroupRequest(" New ", Map.of("currency", "INR")));

        assertThat(g.getName()).isEqualTo("New");
        assertThat(g.getSettingsJson()).containsEntry("currency", "INR");
        assertThat(r.name()).isEqualTo("New");
        verify(groupRepository).saveAndFlush(g);
    }

    @Test
    void updateWithOnlySettingsKeepsTheName() {
        Group g = group(GroupType.FAMILY);
        when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenReturn(access(g, MemberRole.ADMIN));
        service.update(principal, g.getId(), new UpdateGroupRequest(null, Map.of("a", 1)));
        assertThat(g.getName()).isEqualTo("Home");
    }

    @Test
    void updateByANonAdminIsForbiddenAndChangesNothing() {
        Group g = group(GroupType.FAMILY);
        when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenThrow(new ForbiddenException("no"));
        assertThatThrownBy(() -> service.update(principal, g.getId(), new UpdateGroupRequest("Hacked", null)))
                .isInstanceOf(ForbiddenException.class);
        assertThat(g.getName()).isEqualTo("Home");
        verify(groupRepository, never()).saveAndFlush(any(Group.class));
    }

    @Test
    void updateRejectsEmptyPatchBlankNameAndHugeSettings() {
        Group g = group(GroupType.FAMILY);
        lenient().when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenReturn(access(g, MemberRole.ADMIN));
        assertThatThrownBy(() -> service.update(principal, g.getId(), new UpdateGroupRequest(null, null)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.update(principal, g.getId(), new UpdateGroupRequest("  ", null)))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.update(principal, g.getId(),
                new UpdateGroupRequest(null, Map.of("blob", "x".repeat(5000))))).isInstanceOf(BadRequestException.class);
        assertThat(g.getName()).isEqualTo("Home");
    }

    @Test
    void deleteIsASoftDeleteForAdminsOfNonPersonalGroups() {
        Group g = group(GroupType.BUSINESS);
        when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenReturn(access(g, MemberRole.ADMIN));

        service.delete(principal, g.getId());

        assertThat(g.getDeletedAt()).isNotNull();
        verify(groupRepository).saveAndFlush(g);
    }

    @Test
    void deleteRefusesAPersonalGroup() {
        Group g = group(GroupType.PERSONAL);
        when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenReturn(access(g, MemberRole.ADMIN));

        assertThatThrownBy(() -> service.delete(principal, g.getId()))
                .isInstanceOf(ConflictException.class).hasMessageContaining("personal");
        assertThat(g.getDeletedAt()).isNull();
        verify(groupRepository, never()).saveAndFlush(any(Group.class));
    }

    @Test
    void deleteByNonAdminOrOutsiderIsRefused() {
        UUID id = UUID.randomUUID();
        when(accessService.requireRoleForUpdate(id, user, MemberRole.ADMIN)).thenThrow(new ForbiddenException("no"));
        assertThatThrownBy(() -> service.delete(principal, id)).isInstanceOf(ForbiddenException.class);
        org.mockito.Mockito.doThrow(new ResourceNotFoundException("Group not found")).when(accessService).requireRoleForUpdate(id, user, MemberRole.ADMIN);
        assertThatThrownBy(() -> service.delete(principal, id)).isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void theLastAdminMayDeleteTheWholeGroup() {
        Group g = group(GroupType.FAMILY);
        when(accessService.requireRoleForUpdate(g.getId(), user, MemberRole.ADMIN)).thenReturn(access(g, MemberRole.ADMIN));
        // no admin-count check is involved at all
        service.delete(principal, g.getId());
        verify(memberRepository, never()).countByGroupIdAndRole(any(), any());
        assertThat(g.getDeletedAt()).isNotNull();
    }
}
