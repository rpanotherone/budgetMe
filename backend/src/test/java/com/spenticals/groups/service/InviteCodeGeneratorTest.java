package com.spenticals.groups.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.groups.repository.GroupRepository;
import java.util.HashSet;
import java.util.Set;
import org.junit.jupiter.api.Test;

class InviteCodeGeneratorTest {

    private final GroupRepository repository = mock(GroupRepository.class);
    private final InviteCodeGenerator generator = new InviteCodeGenerator(repository);

    @Test
    void codesAreAtLeastTenCharsFitTheColumnAndUseAnUnambiguousAlphabet() {
        assertThat(InviteCodeGenerator.LENGTH).isBetween(10, 20);
        for (int i = 0; i < 2000; i++) {
            assertThat(generator.generate()).hasSize(InviteCodeGenerator.LENGTH).matches("[ABCDEFGHJKMNPQRSTUVWXYZ23456789]+");
        }
        // no look-alikes: 0 O 1 I L
        assertThat(InviteCodeGenerator.ALPHABET).doesNotContain("0", "O", "1", "I", "L");
        assertThat(InviteCodeGenerator.ALPHABET).hasSize(31);
    }

    @Test
    void codesDoNotRepeat() {
        Set<String> seen = new HashSet<>();
        for (int i = 0; i < 20000; i++) {
            seen.add(generator.generate());
        }
        assertThat(seen).hasSize(20000);
    }

    @Test
    void everyAlphabetCharacterShowsUpSoTheDrawIsNotStuck() {
        Set<Character> seen = new HashSet<>();
        for (int i = 0; i < 2000; i++) {
            generator.generate().chars().forEach(c -> seen.add((char) c));
        }
        assertThat(seen).hasSize(InviteCodeGenerator.ALPHABET.length());
    }

    @Test
    void generateUnusedRetriesOnCollisionAndGivesUpAfterEightTries() {
        when(repository.existsByInviteCode(anyString())).thenReturn(true, true, false);
        assertThat(generator.generateUnused()).hasSize(InviteCodeGenerator.LENGTH);
        verify(repository, times(3)).existsByInviteCode(anyString());

        when(repository.existsByInviteCode(anyString())).thenReturn(true);
        assertThatThrownBy(generator::generateUnused).isInstanceOf(IllegalStateException.class);
    }
}
