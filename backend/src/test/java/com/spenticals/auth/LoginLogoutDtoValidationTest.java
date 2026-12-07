package com.spenticals.auth;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.auth.dto.LoginRequest;
import com.spenticals.auth.dto.LogoutRequest;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import java.util.Set;
import java.util.stream.Collectors;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/** Unit layer (catalogue IDs LI-UNIT-xx / LO-UNIT-xx): bean-validation rules of the login/logout request DTOs. */
class LoginLogoutDtoValidationTest {

    private static final Validator V = Validation.buildDefaultValidatorFactory().getValidator();

    private static Set<String> invalid(Object dto) {
        return V.validate(dto).stream().map(v -> v.getPropertyPath().toString()).collect(Collectors.toSet());
    }

    @Test
    @DisplayName("LI-UNIT-01 LoginRequest: username and password are both required and non-blank")
    void loginRequiresBothFields() {
        assertThat(invalid(new LoginRequest("a@b.co", "x"))).isEmpty();
        assertThat(invalid(new LoginRequest(null, "x"))).containsExactly("username");
        assertThat(invalid(new LoginRequest("", "x"))).containsExactly("username");
        assertThat(invalid(new LoginRequest("  \t", "x"))).containsExactly("username");
        assertThat(invalid(new LoginRequest("a@b.co", null))).containsExactly("password");
        assertThat(invalid(new LoginRequest("a@b.co", ""))).containsExactly("password");
        assertThat(invalid(new LoginRequest("a@b.co", "   "))).containsExactly("password");
        assertThat(invalid(new LoginRequest("", ""))).containsExactlyInAnyOrder("username", "password");
    }

    @Test
    @DisplayName("LI-UNIT-02 LoginRequest accepts any non-blank content verbatim (no format rules that could leak policy)")
    void loginAcceptsAnyNonBlankContent() {
        assertThat(invalid(new LoginRequest("9876543210", "p"))).isEmpty();
        assertThat(invalid(new LoginRequest("' OR 1=1 --", "' OR 1=1 --"))).isEmpty();
    }

    @Test
    @DisplayName("LO-UNIT-01 LogoutRequest: refreshToken is required and non-blank")
    void logoutRequiresToken() {
        assertThat(invalid(new LogoutRequest("tok"))).isEmpty();
        assertThat(invalid(new LogoutRequest(null))).containsExactly("refreshToken");
        assertThat(invalid(new LogoutRequest(""))).containsExactly("refreshToken");
        assertThat(invalid(new LogoutRequest("   "))).containsExactly("refreshToken");
    }
}
