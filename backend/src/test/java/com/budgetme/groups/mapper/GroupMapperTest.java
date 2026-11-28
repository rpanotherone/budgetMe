package com.budgetme.groups.mapper;

import static org.assertj.core.api.Assertions.assertThat;

import com.budgetme.common.enums.GroupType;
import com.budgetme.common.enums.MemberRole;
import com.budgetme.groups.dto.GroupResponse;
import com.budgetme.groups.dto.MemberResponse;
import com.budgetme.groups.entity.Group;
import com.budgetme.groups.entity.GroupMember;
import com.budgetme.users.entity.User;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class GroupMapperTest {

    private final GroupMapper mapper = new GroupMapper();

    private Group group(GroupType type) {
        Group g = new Group();
        g.setId(UUID.randomUUID());
        g.setName("Home");
        g.setType(type);
        g.setInviteCode("ABCDEFGHJKMN");
        return g;
    }

    @Test
    void inviteCodeIsShownOnlyToAdminsOfNonPersonalGroups() {
        assertThat(mapper.toResponse(group(GroupType.FAMILY), MemberRole.ADMIN, 2).inviteCode()).isEqualTo("ABCDEFGHJKMN");
        assertThat(mapper.toResponse(group(GroupType.BUSINESS), MemberRole.ADMIN, 2).inviteCode()).isEqualTo("ABCDEFGHJKMN");
        assertThat(mapper.toResponse(group(GroupType.FAMILY), MemberRole.EDITOR, 2).inviteCode()).isNull();
        assertThat(mapper.toResponse(group(GroupType.FAMILY), MemberRole.VIEWER, 2).inviteCode()).isNull();
        assertThat(mapper.toResponse(group(GroupType.PERSONAL), MemberRole.ADMIN, 1).inviteCode()).isNull();
    }

    @Test
    void responseCarriesOwnerRoleAndCount() {
        User owner = new User();
        owner.setId(UUID.randomUUID());
        Group g = group(GroupType.FAMILY);
        g.setOwner(owner);
        GroupResponse r = mapper.toResponse(g, MemberRole.VIEWER, 5);
        assertThat(r.ownerId()).isEqualTo(owner.getId());
        assertThat(r.myRole()).isEqualTo(MemberRole.VIEWER);
        assertThat(r.memberCount()).isEqualTo(5);
        assertThat(mapper.toResponse(group(GroupType.FAMILY), MemberRole.VIEWER, 1).ownerId()).isNull();
    }

    @Test
    void memberEmailOnlyWhenAskedAndMissingNameGetsAPlaceholder() {
        User u = new User();
        u.setId(UUID.randomUUID());
        u.setEmail("m@example.com");
        u.setFullName(null);
        GroupMember m = new GroupMember();
        m.setUser(u);
        m.setRole(MemberRole.EDITOR);

        MemberResponse hidden = mapper.toMember(m, false);
        assertThat(hidden.email()).isNull();
        assertThat(hidden.displayName()).isEqualTo("Member");
        assertThat(hidden.role()).isEqualTo(MemberRole.EDITOR);

        u.setFullName("  ");
        assertThat(mapper.toMember(m, true).displayName()).isEqualTo("Member");
        u.setFullName("Asha");
        MemberResponse shown = mapper.toMember(m, true);
        assertThat(shown.email()).isEqualTo("m@example.com");
        assertThat(shown.displayName()).isEqualTo("Asha");
    }
}
