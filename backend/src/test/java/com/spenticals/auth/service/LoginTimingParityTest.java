package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.LoginRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

/** BE-070: every failing login does exactly one BCrypt compare (call count of an encoder spy, not wall-clock). */
class LoginTimingParityTest {

    private final PasswordEncoder enc = mock(PasswordEncoder.class);
    private final UserRepository users = mock(UserRepository.class);
    private AuthServiceImpl service;

    private AuthServiceImpl service() {
        when(enc.encode(any())).thenReturn("DUMMY-HASH");
        SpenticalsProperties p = new SpenticalsProperties();
        p.getSecurity().getLoginThrottle().setEnabled(false);
        return new AuthServiceImpl(users, enc, mock(JwtService.class), new InMemoryRefreshTokenStore(),
                new InMemoryVerificationCodeStore(), p, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));
    }

    private void user(UserStatus status, String hash) {
        User u = new User();
        u.setId(UUID.randomUUID());
        u.setEmail("known@example.com");
        u.setStatus(status);
        u.setPasswordHash(hash);
        when(users.findByEmailIgnoreCase("known@example.com")).thenReturn(Optional.of(u));
    }

    private void failLogin(String username) {
        assertThatThrownBy(() -> service.login(new LoginRequest(username, "some-password"), "1.1.1.1"))
                .isInstanceOf(UnauthorizedException.class).hasMessage("Invalid username or password");
    }

    @Test
    void unknownInactiveAndHashlessUsersCompareExactlyOnceAgainstTheDummyHash() {
        service = service();
        when(users.findByEmailIgnoreCase("nobody@example.com")).thenReturn(Optional.empty());
        failLogin("nobody@example.com");
        verify(enc, times(1)).matches(eq("some-password"), eq("DUMMY-HASH"));

        user(UserStatus.INACTIVE, "real-hash");
        failLogin("known@example.com");
        verify(enc, times(2)).matches(eq("some-password"), eq("DUMMY-HASH"));
        verify(enc, never()).matches(anyString(), eq("real-hash")); // the real hash is not touched for inactive users

        user(UserStatus.ACTIVE, null);
        failLogin("known@example.com");
        verify(enc, times(3)).matches(eq("some-password"), eq("DUMMY-HASH"));

        failLogin("a\u0000b@example.com"); // control characters: same work as an unknown user
        verify(enc, times(4)).matches(eq("some-password"), eq("DUMMY-HASH"));
    }

    @Test
    void knownActiveUserWithWrongPasswordAlsoDoesExactlyOneCompare() {
        service = service();
        user(UserStatus.ACTIVE, "real-hash");
        when(enc.matches(any(), eq("real-hash"))).thenReturn(false);
        failLogin("known@example.com");
        verify(enc, times(1)).matches(any(), any());
        verify(enc, times(1)).matches(eq("some-password"), eq("real-hash"));
    }
}
