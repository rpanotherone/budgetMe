package com.budgetme.groups.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.budgetme.common.enums.GroupType;
import com.budgetme.common.enums.MemberRole;
import com.budgetme.common.exception.ConflictException;
import com.budgetme.common.exception.ForbiddenException;
import com.budgetme.common.exception.ResourceNotFoundException;
import com.budgetme.common.exception.TooManyRequestsException;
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
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class GroupInviteServiceImplTest {

    @Mock
    private CurrentUserService currentUserService;
    @Mock
    private GroupAccessService accessService;
    @Mock
    private GroupMemberService memberService;
    @Mock
    private GroupRepository groupRepository;
    @Mock
    private GroupMemberRepository memberRepository;
    @Mock
    private InviteCodeGenerator inviteCodeGenerator;
    @Mock
    private GroupJoinThrottle joinThrottle;

    private GroupInviteServiceImpl service;
    private final Principal principal = () -> "user@example.com";
    private User user;
    private Group group;

    @BeforeEach
    void setUp() {
        service = new GroupInviteServiceImpl(currentUserService, accessService, memberService, groupRepository,
                memberRepository, inviteCodeGenerator, joinThrottle, new GroupValidator(), new GroupMapper());
        user = new User();
        user.setId(UUID.randomUUID());
        lenient().when(currentUserService.requireActiveUser(principal)).thenReturn(user);
        group = new Group();
        group.setId(UUID.randomUUID());
        group.setType(GroupType.FAMILY);
        group.setName("Home");
        group.setInviteCode("ABCDEFGHJKMN");
    }

    private GroupMember member(MemberRole role) {
        GroupMember m = new GroupMember();
        m.setGroup(group);
        m.setUser(user);
        m.setRole(role);
        return m;
    }

    @Test
    void joinAddsTheCallerAsViewerAndReturns201Semantics() {
        when(groupRepository.lockJoinableByInviteCode("ABCDEFGHJKMN", GroupType.PERSONAL)).thenReturn(Optional.of(group));
        when(memberRepository.findActiveMembership(group.getId(), user.getId())).thenReturn(Optional.empty());
        when(memberService.addMember(group, user, MemberRole.VIEWER, null)).thenReturn(member(MemberRole.VIEWER));
        when(memberRepository.countByGroupId(group.getId())).thenReturn(2L);

        JoinResult r = service.joinByCode(principal, new JoinGroupRequest("  abcdefghjkmn "), "1.2.3.4");

        assertThat(r.created()).isTrue();
        assertThat(r.group().myRole()).isEqualTo(MemberRole.VIEWER);
        assertThat(r.group().memberCount()).isEqualTo(2);
        assertThat(r.group().inviteCode()).isNull();
        verify(memberService).addMember(group, user, MemberRole.VIEWER, null); // never EDITOR or ADMIN silently
    }

    @Test
    void joinIsRateLimitedBeforeAnythingIsLookedUp() {
        var order = inOrder(joinThrottle, groupRepository);
        when(groupRepository.lockJoinableByInviteCode(any(), any())).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.joinByCode(principal, new JoinGroupRequest("ABCDEFGHJKMN"), "1.2.3.4"))
                .isInstanceOf(ResourceNotFoundException.class);

        order.verify(joinThrottle).begin(user.getId(), "1.2.3.4");
        order.verify(groupRepository).lockJoinableByInviteCode("ABCDEFGHJKMN", GroupType.PERSONAL);
    }

    @Test
    void joinOverTheRateLimitIs429AndNeverTouchesTheDatabase() {
        doThrow(new TooManyRequestsException("slow down", 30)).when(joinThrottle).begin(user.getId(), "1.2.3.4");
        assertThatThrownBy(() -> service.joinByCode(principal, new JoinGroupRequest("ABCDEFGHJKMN"), "1.2.3.4"))
                .isInstanceOf(TooManyRequestsException.class);
        verify(groupRepository, never()).lockJoinableByInviteCode(any(), any());
        verify(memberService, never()).addMember(any(), any(), any(), any());
    }

    @Test
    void unknownRotatedArchivedOrPersonalCodeIs404() {
        when(groupRepository.lockJoinableByInviteCode(eq("ABCDEFGHJKMN"), eq(GroupType.PERSONAL))).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.joinByCode(principal, new JoinGroupRequest("ABCDEFGHJKMN"), "ip"))
                .isInstanceOf(ResourceNotFoundException.class).hasMessage(GroupValidator.INVITE_INVALID_MESSAGE);
        verify(memberService, never()).addMember(any(), any(), any(), any());
        // (the query itself excludes archived groups and the PERSONAL type; see the Postgres end-to-end tests)
    }

    @Test
    void malformedCodeIsTheSame404AndSkipsTheLookup() {
        for (String bad : new String[] {"short", "WAY-TOO-LONG-CODE-0123456789", "bad code!!!!!"}) {
            assertThatThrownBy(() -> service.joinByCode(principal, new JoinGroupRequest(bad), "ip"))
                    .isInstanceOf(ResourceNotFoundException.class).hasMessage(GroupValidator.INVITE_INVALID_MESSAGE);
        }
        verify(groupRepository, never()).lockJoinableByInviteCode(any(), any());
    }

    @Test
    void joiningTwiceIsIdempotentAndKeepsTheExistingRole() {
        when(groupRepository.lockJoinableByInviteCode("ABCDEFGHJKMN", GroupType.PERSONAL)).thenReturn(Optional.of(group));
        when(memberRepository.findActiveMembership(group.getId(), user.getId())).thenReturn(Optional.of(member(MemberRole.EDITOR)));
        when(memberRepository.countByGroupId(group.getId())).thenReturn(3L);

        JoinResult r = service.joinByCode(principal, new JoinGroupRequest("ABCDEFGHJKMN"), "ip");

        assertThat(r.created()).isFalse();
        assertThat(r.group().myRole()).isEqualTo(MemberRole.EDITOR);
        verify(memberService, never()).addMember(any(), any(), any(), any());
    }

    @Test
    void rotateReplacesTheCodeStampsTheTimeAndNeedsAdmin() {
        GroupAccess access = new GroupAccess(group, member(MemberRole.ADMIN), user);
        when(accessService.requireRoleForUpdate(group.getId(), user, MemberRole.ADMIN)).thenReturn(access);
        when(inviteCodeGenerator.generateUnused()).thenReturn("NEWCODE23456");
        when(groupRepository.saveAndFlush(group)).thenReturn(group);

        InviteCodeResponse r = service.rotate(principal, group.getId());

        assertThat(r.inviteCode()).isEqualTo("NEWCODE23456");
        assertThat(group.getInviteCode()).isEqualTo("NEWCODE23456");
        assertThat(group.getInviteCodeRotatedAt()).isNotNull();
        assertThat(r.rotatedAt()).isEqualTo(group.getInviteCodeRotatedAt());
    }

    @Test
    void rotateByNonAdminIs403AndKeepsTheCode() {
        when(accessService.requireRoleForUpdate(group.getId(), user, MemberRole.ADMIN)).thenThrow(new ForbiddenException("no"));
        assertThatThrownBy(() -> service.rotate(principal, group.getId())).isInstanceOf(ForbiddenException.class);
        assertThat(group.getInviteCode()).isEqualTo("ABCDEFGHJKMN");
        verify(inviteCodeGenerator, never()).generateUnused();
    }

    @Test
    void rotateOfAPersonalGroupIs409() {
        group.setType(GroupType.PERSONAL);
        when(accessService.requireRoleForUpdate(group.getId(), user, MemberRole.ADMIN))
                .thenReturn(new GroupAccess(group, member(MemberRole.ADMIN), user));
        assertThatThrownBy(() -> service.rotate(principal, group.getId()))
                .isInstanceOf(ConflictException.class).hasMessageContaining("personal");
        assertThat(group.getInviteCode()).isEqualTo("ABCDEFGHJKMN");
    }
}
