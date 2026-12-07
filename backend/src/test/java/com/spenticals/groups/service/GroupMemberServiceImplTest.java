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
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class GroupMemberServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private GroupMemberRepository memberRepository;

    private GroupMemberServiceImpl service;
    private final Principal principal = () -> "admin@example.com";
    private User caller;
    private User other;
    private Group group;
    private GroupMember callerMembership;
    private GroupMember otherMembership;

    @BeforeEach
    void setUp() {
        service = new GroupMemberServiceImpl(currentUserService, accessService, memberRepository, new GroupValidator(),
                new GroupMapper());
        caller = user("admin@example.com", "Admin");
        other = user("other@example.com", "Other");
        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(caller);
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        callerMembership = member(caller, MemberRole.ADMIN);
        otherMembership = member(other, MemberRole.VIEWER);
        lenient().when(memberRepository.findInGroupWithUser(group.getId(), other.getId()))
                .thenReturn(Optional.of(otherMembership));
        lenient().when(memberRepository.findInGroupWithUser(group.getId(), caller.getId()))
                .thenReturn(Optional.of(callerMembership));
    }

    private User user(String email, String name) {
        User u = new User();
        u.setId(UUID.randomUUID());
        u.setEmail(email);
        u.setFullName(name);
        return u;
    }

    private GroupMember member(User u, MemberRole role) {
        GroupMember m = new GroupMember();
        m.setGroup(group);
        m.setUser(u);
        m.setRole(role);
        return m;
    }

    private void callerIsAdminForUpdate() {
        lenient().when(accessService.requireRoleForUpdate(group.getId(), caller, MemberRole.ADMIN))
                .thenReturn(new GroupAccess(group, callerMembership, caller));
        lenient().when(accessService.requireMemberForUpdate(group.getId(), caller))
                .thenReturn(new GroupAccess(group, callerMembership, caller));
    }

    private ChangeMemberRoleRequest role(String r) {
        return new ChangeMemberRoleRequest(r);
    }

    // ---- list ---------------------------------------------------------------------------------------------------

    @Test
    void listShowsEmailsToAdminsOnly() {
        when(memberRepository.findAllVisibleTo(group.getId(), caller.getId()))
                .thenReturn(List.of(callerMembership, otherMembership));
        when(accessService.requireMember(group.getId(), caller)).thenReturn(new GroupAccess(group, callerMembership, caller));
        List<MemberResponse> asAdmin = service.list(principal, group.getId());
        assertThat(asAdmin).extracting(MemberResponse::email).containsExactly("admin@example.com", "other@example.com");

        callerMembership.setRole(MemberRole.EDITOR);
        assertThat(service.list(principal, group.getId())).extracting(MemberResponse::email).containsOnlyNulls();
        callerMembership.setRole(MemberRole.VIEWER);
        List<MemberResponse> asViewer = service.list(principal, group.getId());
        assertThat(asViewer).extracting(MemberResponse::email).containsOnlyNulls();
        assertThat(asViewer).extracting(MemberResponse::displayName).containsExactly("Admin", "Other");
    }

    @Test
    void listOfAForeignGroupIs404AndReadsNoMembers() {
        when(accessService.requireMember(group.getId(), caller)).thenThrow(new ResourceNotFoundException("Group not found"));
        assertThatThrownBy(() -> service.list(principal, group.getId())).isInstanceOf(ResourceNotFoundException.class);
        verify(memberRepository, never()).findAllVisibleTo(any(), any());
    }

    // ---- change role --------------------------------------------------------------------------------------------

    @Test
    void adminChangesARole() {
        callerIsAdminForUpdate();
        MemberResponse r = service.changeRole(principal, group.getId(), other.getId(), role("editor"));
        assertThat(otherMembership.getRole()).isEqualTo(MemberRole.EDITOR);
        assertThat(r.role()).isEqualTo(MemberRole.EDITOR);
        assertThat(r.email()).isEqualTo("other@example.com"); // the caller is an admin
        verify(memberRepository).saveAndFlush(otherMembership);
    }

    @Test
    void unknownRoleIs400AndNothingIsLocked() {
        for (String bad : new String[] {"OWNER", "", "  ", "admin2", null}) {
            assertThatThrownBy(() -> service.changeRole(principal, group.getId(), other.getId(), role(bad)))
                    .isInstanceOf(BadRequestException.class).hasMessageContaining("ADMIN, EDITOR, VIEWER");
        }
        verify(accessService, never()).requireRoleForUpdate(any(), any(), any());
        verify(memberRepository, never()).saveAndFlush(any(GroupMember.class));
    }

    @Test
    void nonAdminCannotChangeRoles() {
        when(accessService.requireRoleForUpdate(group.getId(), caller, MemberRole.ADMIN)).thenThrow(new ForbiddenException("no"));
        assertThatThrownBy(() -> service.changeRole(principal, group.getId(), other.getId(), role("ADMIN")))
                .isInstanceOf(ForbiddenException.class);
        assertThat(otherMembership.getRole()).isEqualTo(MemberRole.VIEWER);
        verify(memberRepository, never()).saveAndFlush(any(GroupMember.class));
    }

    @Test
    void lastAdminCannotBeDemoted() {
        callerIsAdminForUpdate();
        when(memberRepository.countByGroupIdAndRole(group.getId(), MemberRole.ADMIN)).thenReturn(1L);

        assertThatThrownBy(() -> service.changeRole(principal, group.getId(), caller.getId(), role("EDITOR")))
                .isInstanceOf(ConflictException.class).hasMessageContaining("at least one admin");
        assertThat(callerMembership.getRole()).isEqualTo(MemberRole.ADMIN);
        verify(memberRepository, never()).saveAndFlush(any(GroupMember.class));
    }

    @Test
    void anAdminCanBeDemotedWhenAnotherAdminExists() {
        callerIsAdminForUpdate();
        otherMembership.setRole(MemberRole.ADMIN);
        when(memberRepository.countByGroupIdAndRole(group.getId(), MemberRole.ADMIN)).thenReturn(2L);

        service.changeRole(principal, group.getId(), other.getId(), role("VIEWER"));

        assertThat(otherMembership.getRole()).isEqualTo(MemberRole.VIEWER);
    }

    @Test
    void promotingNeverNeedsTheAdminCountAndSameRoleIsANoOp() {
        callerIsAdminForUpdate();
        service.changeRole(principal, group.getId(), other.getId(), role("ADMIN"));
        assertThat(otherMembership.getRole()).isEqualTo(MemberRole.ADMIN);
        verify(memberRepository, never()).countByGroupIdAndRole(any(), any());

        service.changeRole(principal, group.getId(), other.getId(), role("ADMIN")); // no change
        verify(memberRepository).saveAndFlush(otherMembership); // only the first call wrote
    }

    @Test
    void changeRoleOfANonMemberIs404() {
        callerIsAdminForUpdate();
        UUID stranger = UUID.randomUUID();
        when(memberRepository.findInGroupWithUser(group.getId(), stranger)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.changeRole(principal, group.getId(), stranger, role("EDITOR")))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage("Member not found");
    }

    @Test
    void membersOfAPersonalGroupCannotChange() {
        group.setType(GroupType.PERSONAL);
        callerIsAdminForUpdate();
        assertThatThrownBy(() -> service.changeRole(principal, group.getId(), caller.getId(), role("VIEWER")))
                .isInstanceOf(ConflictException.class).hasMessageContaining("personal");
    }

    // ---- remove / leave -----------------------------------------------------------------------------------------

    @Test
    void adminRemovesAMember() {
        callerIsAdminForUpdate();
        service.remove(principal, group.getId(), other.getId());
        verify(memberRepository).delete(otherMembership);
        verify(accessService).requireRoleForUpdate(group.getId(), caller, MemberRole.ADMIN);
    }

    @Test
    void nonAdminCannotRemoveSomeoneElse() {
        when(accessService.requireRoleForUpdate(group.getId(), caller, MemberRole.ADMIN)).thenThrow(new ForbiddenException("no"));
        assertThatThrownBy(() -> service.remove(principal, group.getId(), other.getId()))
                .isInstanceOf(ForbiddenException.class);
        verify(memberRepository, never()).delete(any());
    }

    @Test
    void removingAnAdminIsRefusedWhenItIsTheLastOne() {
        callerIsAdminForUpdate();
        when(memberRepository.countByGroupIdAndRole(group.getId(), MemberRole.ADMIN)).thenReturn(1L);
        assertThatThrownBy(() -> service.remove(principal, group.getId(), caller.getId()))
                .isInstanceOf(ConflictException.class).hasMessageContaining("at least one admin");
        verify(memberRepository, never()).delete(any());
    }

    @Test
    void anAdminRemovingThemselvesIsTheLeavePathAndNeedsOnlyMembership() {
        callerIsAdminForUpdate();
        when(memberRepository.countByGroupIdAndRole(group.getId(), MemberRole.ADMIN)).thenReturn(2L);

        service.remove(principal, group.getId(), caller.getId());

        verify(memberRepository).delete(callerMembership);
        verify(accessService).requireMemberForUpdate(group.getId(), caller);
        verify(accessService, never()).requireRoleForUpdate(any(), any(), any());
    }

    @Test
    void aViewerMayLeaveThroughRemoveOnThemselvesAndThroughLeave() {
        callerMembership.setRole(MemberRole.VIEWER);
        callerIsAdminForUpdate();
        service.remove(principal, group.getId(), caller.getId());
        service.leave(principal, group.getId());
        verify(memberRepository, org.mockito.Mockito.times(2)).delete(callerMembership);
        verify(memberRepository, never()).countByGroupIdAndRole(any(), any()); // only admins are counted
    }

    @Test
    void leaveByTheLastAdminIs409() {
        callerIsAdminForUpdate();
        when(memberRepository.countByGroupIdAndRole(group.getId(), MemberRole.ADMIN)).thenReturn(1L);
        assertThatThrownBy(() -> service.leave(principal, group.getId()))
                .isInstanceOf(ConflictException.class).hasMessageContaining("at least one admin");
        verify(memberRepository, never()).delete(any());
    }

    @Test
    void leaveOfAPersonalGroupIs409() {
        group.setType(GroupType.PERSONAL);
        callerIsAdminForUpdate();
        assertThatThrownBy(() -> service.leave(principal, group.getId()))
                .isInstanceOf(ConflictException.class).hasMessageContaining("personal");
        verify(memberRepository, never()).delete(any());
    }

    @Test
    void leaveOrRemoveOfAForeignGroupIs404() {
        when(accessService.requireMemberForUpdate(group.getId(), caller)).thenThrow(new ResourceNotFoundException("Group not found"));
        assertThatThrownBy(() -> service.leave(principal, group.getId())).isInstanceOf(ResourceNotFoundException.class);
        assertThatThrownBy(() -> service.remove(principal, group.getId(), caller.getId()))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void removeOfAnUnknownMemberIs404() {
        callerIsAdminForUpdate();
        UUID stranger = UUID.randomUUID();
        when(memberRepository.findInGroupWithUser(group.getId(), stranger)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.remove(principal, group.getId(), stranger))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    // ---- addMember (single entry point for every invite channel) ---------------------------------------------------

    @Test
    void addMemberSavesTheMembershipWithRoleAndInviter() {
        when(memberRepository.saveAndFlush(any(GroupMember.class))).thenAnswer(i -> i.getArgument(0));
        GroupMember added = service.addMember(group, other, MemberRole.VIEWER, caller);
        assertThat(added.getGroup()).isSameAs(group);
        assertThat(added.getUser()).isSameAs(other);
        assertThat(added.getRole()).isEqualTo(MemberRole.VIEWER);
        assertThat(added.getInvitedBy()).isSameAs(caller);
    }

    @Test
    void addMemberRefusesAPersonalGroup() {
        group.setType(GroupType.PERSONAL);
        assertThatThrownBy(() -> service.addMember(group, other, MemberRole.VIEWER, null))
                .isInstanceOf(ConflictException.class);
        verify(memberRepository, never()).saveAndFlush(any(GroupMember.class));
    }
}
