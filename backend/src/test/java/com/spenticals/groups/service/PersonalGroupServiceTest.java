package com.spenticals.groups.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.groups.repository.GroupMemberRepository;
import com.spenticals.groups.repository.GroupRepository;
import com.spenticals.users.entity.User;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class PersonalGroupServiceTest {

    @Mock
    private GroupRepository groupRepository;
    @Mock
    private GroupMemberRepository memberRepository;
    @Mock
    private InviteCodeGenerator inviteCodeGenerator;

    @Test
    void createsAPersonalGroupOwnedByTheUserWithAnAdminMembership() {
        PersonalGroupService service = new PersonalGroupService(groupRepository, memberRepository, inviteCodeGenerator);
        User user = new User();
        user.setId(UUID.randomUUID());
        when(inviteCodeGenerator.generateUnused()).thenReturn("CODE23456789");
        when(groupRepository.saveAndFlush(any(Group.class))).thenAnswer(i -> {
            Group g = i.getArgument(0);
            g.setId(UUID.randomUUID());
            return g;
        });

        Group created = service.createFor(user);

        assertThat(created.getName()).isEqualTo("Personal");
        assertThat(created.getType()).isEqualTo(GroupType.PERSONAL);
        assertThat(created.getOwner()).isSameAs(user);
        assertThat(created.getInviteCode()).isEqualTo("CODE23456789");
        ArgumentCaptor<GroupMember> member = ArgumentCaptor.forClass(GroupMember.class);
        verify(memberRepository).saveAndFlush(member.capture());
        assertThat(member.getValue().getRole()).isEqualTo(MemberRole.ADMIN);
        assertThat(member.getValue().getUser()).isSameAs(user);
        assertThat(member.getValue().getGroup()).isSameAs(created);
    }

    @Test
    void failureToSaveTheGroupPropagatesSoRegistrationRollsBack() {
        PersonalGroupService service = new PersonalGroupService(groupRepository, memberRepository, inviteCodeGenerator);
        when(inviteCodeGenerator.generateUnused()).thenReturn("CODE23456789");
        when(groupRepository.saveAndFlush(any(Group.class))).thenThrow(new IllegalStateException("db down"));
        assertThatThrownBy(() -> service.createFor(new User())).isInstanceOf(IllegalStateException.class);
        verify(memberRepository, never()).saveAndFlush(any(GroupMember.class));
    }
}
