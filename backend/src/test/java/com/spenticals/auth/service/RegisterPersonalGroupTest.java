package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.RegisterRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.groups.service.PersonalGroupService;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

/** Registration and the automatic PERSONAL group: created after the user is flushed, failure aborts registration. */
class RegisterPersonalGroupTest {

    private final UserRepository users = mock(UserRepository.class);
    private final PasswordEncoder encoder = mock(PasswordEncoder.class);
    private final JwtService jwt = mock(JwtService.class);
    private final PersonalGroupService personalGroups = mock(PersonalGroupService.class);
    private final InMemoryRefreshTokenStore refreshStore = new InMemoryRefreshTokenStore();
    private AuthServiceImpl service;

    @BeforeEach
    void setUp() {
        when(encoder.encode(any())).thenReturn("hash");
        when(jwt.createAccessToken(any())).thenReturn("access-jwt");
        when(jwt.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(900));
        when(users.saveAndFlush(any(User.class))).thenAnswer(i -> {
            User u = i.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });
        service = new AuthServiceImpl(users, encoder, jwt, refreshStore, new InMemoryVerificationCodeStore(),
                relaxed(), personalGroups);
    }

    private RegisterRequest request(String email) {
        return new RegisterRequest(email, null, "Password123!", "Asha Rao", null, null);
    }

    @Test
    void personalGroupIsCreatedForTheSavedUserAfterTheUserWasFlushed() {
        service.register(request("new@example.com"));

        var order = inOrder(users, personalGroups);
        order.verify(users).saveAndFlush(any(User.class));
        order.verify(personalGroups).createFor(org.mockito.ArgumentMatchers.argThat(
                u -> u.getId() != null && "new@example.com".equals(u.getEmail())));
    }

    @Test
    void ifThePersonalGroupFailsRegistrationFailsAndNoTokensAreIssued() {
        when(personalGroups.createFor(any(User.class))).thenThrow(new IllegalStateException("db"));

        assertThatThrownBy(() -> service.register(request("new@example.com"))).isInstanceOf(IllegalStateException.class);

        verify(jwt, never()).createAccessToken(any()); // the surrounding transaction rolls the user back
    }

    @Test
    void aDuplicateEmailNeverCreatesAGroup() {
        when(users.existsByEmailIgnoreCase("dup@example.com")).thenReturn(true);

        assertThatThrownBy(() -> service.register(request("dup@example.com"))).isInstanceOf(ConflictException.class);

        verify(personalGroups, never()).createFor(any(User.class));
        assertThat(refreshStore).isNotNull();
    }

    private static SpenticalsProperties relaxed() {
        SpenticalsProperties p = new SpenticalsProperties();
        p.getSecurity().setRequireVerifiedEmail(false); // the proof itself: ProfileModesE2ETest
        return p;
    }
}
