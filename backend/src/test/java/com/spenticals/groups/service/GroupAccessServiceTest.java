package com.spenticals.groups.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.repository.GroupRepository;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class GroupAccessServiceTest {

    @Mock
    private GroupRepository groupRepository;
    @Mock
    private GroupMemberRepository memberRepository;
    @Mock
    private CurrentUserService currentUserService;

    private GroupAccessService service;
    private final UUID groupId = UUID.randomUUID();
    private User user;
    private Group group;

    @BeforeEach
    void setUp() {
        service = new GroupAccessService(groupRepository, memberRepository, currentUserService);
        user = new User();
        user.setId(UUID.randomUUID());
        group = new Group();
        group.setId(groupId);
        group.setType(GroupType.FAMILY);
    }

    private GroupMember membership(MemberRole role) {
        GroupMember m = new GroupMember();
        m.setGroup(group);
        m.setUser(user);
        m.setRole(role);
        return m;
    }

    @Test
    void requireMemberReturnsGroupRoleAndUser() {
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(MemberRole.VIEWER)));

        GroupAccess access = service.requireMember(groupId, user);

        assertThat(access.group()).isSameAs(group);
        assertThat(access.role()).isEqualTo(MemberRole.VIEWER);
        assertThat(access.user()).isSameAs(user);
        assertThat(access.groupId()).isEqualTo(groupId);
    }

    @Test
    void nonMemberArchivedOrUnknownGroupIsTheSame404() {
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.requireMember(groupId, user))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Group not found");
        assertThatThrownBy(() -> service.requireRole(groupId, user, MemberRole.VIEWER))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Group not found");
        assertThatThrownBy(() -> service.requireRole(groupId, user, MemberRole.ADMIN))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Group not found"); // never 403 for outsiders
    }

    @Test
    void requireRoleOrdersAdminAboveEditorAboveViewer() {
        for (MemberRole have : MemberRole.values()) {
            when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(have)));
            for (MemberRole need : MemberRole.values()) {
                if (have.ordinal() <= need.ordinal()) {
                    assertThat(service.requireRole(groupId, user, need).role()).isEqualTo(have);
                } else {
                    assertThatThrownBy(() -> service.requireRole(groupId, user, need))
                            .as(have + " needs " + need).isInstanceOf(ForbiddenException.class);
                }
            }
        }
    }

    @Test
    void viewerCannotEditAndEditorCannotAdminister() {
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(MemberRole.VIEWER)));
        assertThatThrownBy(() -> service.requireRole(groupId, user, MemberRole.EDITOR)).isInstanceOf(ForbiddenException.class);
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(MemberRole.EDITOR)));
        assertThat(service.requireRole(groupId, user, MemberRole.EDITOR)).isNotNull();
        assertThatThrownBy(() -> service.requireRole(groupId, user, MemberRole.ADMIN)).isInstanceOf(ForbiddenException.class);
    }

    @Test
    void principalOverloadsResolveTheUserFirst() {
        java.security.Principal principal = () -> "user@example.com";
        when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(MemberRole.ADMIN)));

        assertThat(service.requireMember(groupId, principal).role()).isEqualTo(MemberRole.ADMIN);
        assertThat(service.requireRole(groupId, principal, MemberRole.ADMIN).role()).isEqualTo(MemberRole.ADMIN);
    }

    @Test
    void forUpdateLocksTheGroupBeforeReadingTheMembership() {
        when(groupRepository.lockActiveForMember(groupId, user.getId())).thenReturn(Optional.of(group));
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(MemberRole.ADMIN)));

        GroupAccess access = service.requireRoleForUpdate(groupId, user, MemberRole.ADMIN);

        assertThat(access.group()).isSameAs(group);
        var order = org.mockito.Mockito.inOrder(groupRepository, memberRepository);
        order.verify(groupRepository).lockActiveForMember(groupId, user.getId());
        order.verify(memberRepository).findActiveMembership(groupId, user.getId());
    }

    @Test
    void forUpdateGives404WhenTheLockFindsNothingAndWhenTheMembershipVanishedMeanwhile() {
        when(groupRepository.lockActiveForMember(groupId, user.getId())).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.requireMemberForUpdate(groupId, user)).isInstanceOf(ResourceNotFoundException.class);
        verify(memberRepository, never()).findActiveMembership(groupId, user.getId());

        // removed by a transaction that held the lock before us: the re-read after the lock catches it
        when(groupRepository.lockActiveForMember(groupId, user.getId())).thenReturn(Optional.of(group));
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.requireRoleForUpdate(groupId, user, MemberRole.ADMIN))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void forUpdateStillEnforcesTheRoleAfterTheLock() {
        when(groupRepository.lockActiveForMember(groupId, user.getId())).thenReturn(Optional.of(group));
        when(memberRepository.findActiveMembership(groupId, user.getId())).thenReturn(Optional.of(membership(MemberRole.EDITOR)));
        assertThatThrownBy(() -> service.requireRoleForUpdate(groupId, user, MemberRole.ADMIN))
                .isInstanceOf(ForbiddenException.class);
    }
}
