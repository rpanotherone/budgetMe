package com.spenticals.common.enums;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class MemberRoleTest {

    @Test
    void adminIsAboveEditorIsAboveViewer() {
        assertThat(MemberRole.ADMIN.isAtLeast(MemberRole.ADMIN)).isTrue();
        assertThat(MemberRole.ADMIN.isAtLeast(MemberRole.EDITOR)).isTrue();
        assertThat(MemberRole.ADMIN.isAtLeast(MemberRole.VIEWER)).isTrue();
        assertThat(MemberRole.EDITOR.isAtLeast(MemberRole.ADMIN)).isFalse();
        assertThat(MemberRole.EDITOR.isAtLeast(MemberRole.EDITOR)).isTrue();
        assertThat(MemberRole.EDITOR.isAtLeast(MemberRole.VIEWER)).isTrue();
        assertThat(MemberRole.VIEWER.isAtLeast(MemberRole.ADMIN)).isFalse();
        assertThat(MemberRole.VIEWER.isAtLeast(MemberRole.EDITOR)).isFalse();
        assertThat(MemberRole.VIEWER.isAtLeast(MemberRole.VIEWER)).isTrue();
    }
}
