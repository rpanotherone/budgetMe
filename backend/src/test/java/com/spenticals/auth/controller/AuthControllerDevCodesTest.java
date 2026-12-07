package com.spenticals.auth.controller;

import static org.hamcrest.Matchers.nullValue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.auth.security.JwtService;
import com.spenticals.auth.service.AuthServiceImpl;
import com.spenticals.auth.service.InMemoryRefreshTokenStore;
import com.spenticals.auth.service.InMemoryVerificationCodeStore;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.ApiExceptionHandler;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.time.Instant;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;

/**
 * Standalone MockMvc test: real AuthController + real AuthServiceImpl + in-memory stores,
 * mocked repository. No Spring context, Postgres or Redis required.
 */
@ExtendWith(MockitoExtension.class)
class AuthControllerDevCodesTest {

    @Mock
    private UserRepository userRepository;
    @Mock
    private PasswordEncoder passwordEncoder;
    @Mock
    private JwtService jwtService;

    private final SpenticalsProperties properties = withoutCooldown();

    private static SpenticalsProperties withoutCooldown() {
        SpenticalsProperties p = new SpenticalsProperties();
        p.getSecurity().setOtpResendCooldownSeconds(0);
        return p;
    }
    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        lenient().when(jwtService.createAccessToken(any())).thenReturn("access-jwt");
        lenient().when(jwtService.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(900));
        User active = new User();
        active.setId(java.util.UUID.randomUUID());
        active.setEmail("user@example.com");
        active.setPasswordHash("hash");
        active.setStatus(UserStatus.ACTIVE);
        lenient().when(userRepository.findByEmailIgnoreCase("user@example.com")).thenReturn(Optional.of(active));
        lenient().when(userRepository.findByEmailIgnoreCase("ghost@example.com")).thenReturn(Optional.empty());
        User inactive = new User();
        inactive.setId(java.util.UUID.randomUUID());
        inactive.setEmail("off@example.com");
        inactive.setStatus(UserStatus.INACTIVE);
        lenient().when(userRepository.findByEmailIgnoreCase("off@example.com")).thenReturn(Optional.of(inactive));

        AuthServiceImpl service = new AuthServiceImpl(userRepository, passwordEncoder, jwtService,
                new InMemoryRefreshTokenStore(), new InMemoryVerificationCodeStore(), properties, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));
        ObjectMapper om = new ObjectMapper().registerModule(new JavaTimeModule());
        mvc = MockMvcBuilders.standaloneSetup(new AuthController(service))
                .setControllerAdvice(new ApiExceptionHandler())
                .setMessageConverters(new MappingJackson2HttpMessageConverter(om))
                .build();
    }

    private org.springframework.test.web.servlet.ResultActions postJson(String path, String body) throws Exception {
        return mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private String forgot(String dest) throws Exception {
        return postJson("/auth/password/forgot", "{\"destination\":\"" + dest + "\"}")
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
    }

    @Test
    void otpSendOmitsDevOtpWhenFlagOff() throws Exception {
        postJson("/auth/otp/send", "{\"destination\":\"user@example.com\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.destination").value("user@example.com"))
                .andExpect(jsonPath("$.data.devOtp").value(nullValue()));
    }

    @Test
    void otpSendReturnsDevOtpWhenFlagOn() throws Exception {
        properties.getSecurity().setExposeDevCodes(true);
        postJson("/auth/otp/send", "{\"destination\":\"user@example.com\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.devOtp").isString())
                .andExpect(jsonPath("$.data.devOtp").value(org.hamcrest.Matchers.matchesPattern("\\d{6}")));
    }

    @Test
    void forgotPasswordFlagOffIsAcceptedWithNullToken() throws Exception {
        postJson("/auth/password/forgot", "{\"destination\":\"user@example.com\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.accepted").value(true))
                .andExpect(jsonPath("$.data.devResetToken").value(nullValue()));
    }

    @Test
    void forgotPasswordBodiesIdenticalForExistingUnknownAndInactive_flagOff() throws Exception {
        String existing = forgot("user@example.com");
        assertThat(forgot("ghost@example.com")).isEqualTo(existing);
        assertThat(forgot("off@example.com")).isEqualTo(existing);
    }

    @Test
    void forgotPasswordFlagOnExistingGetsTokenUnknownAndInactiveDoNot() throws Exception {
        properties.getSecurity().setExposeDevCodes(true);
        postJson("/auth/password/forgot", "{\"destination\":\"user@example.com\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.accepted").value(true))
                .andExpect(jsonPath("$.data.devResetToken").isString());
        for (String d : new String[] {"ghost@example.com", "off@example.com"}) {
            postJson("/auth/password/forgot", "{\"destination\":\"" + d + "\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.accepted").value(true))
                    .andExpect(jsonPath("$.data.devResetToken").value(nullValue()));
        }
    }

    @Test
    void otpVerifyLocksOutAfterFiveWrongAttemptsOverHttp() throws Exception {
        properties.getSecurity().setExposeDevCodes(true);
        String resp = postJson("/auth/otp/send", "{\"destination\":\"user@example.com\"}")
                .andReturn().getResponse().getContentAsString();
        String otp = new ObjectMapper().readTree(resp).path("data").path("devOtp").asText();
        String wrong = otp.equals("000000") ? "111111" : "000000";
        String badBody = "{\"destination\":\"user@example.com\",\"otp\":\"" + wrong + "\"}";
        String goodBody = "{\"destination\":\"user@example.com\",\"otp\":\"" + otp + "\"}";

        for (int i = 0; i < 5; i++) {
            postJson("/auth/otp/verify", badBody).andExpect(status().isBadRequest());
        }
        postJson("/auth/otp/verify", goodBody)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.message").value("OTP is invalid or expired"));
    }

    @Test
    void otpVerifyHappyPathReturnsTokensAndSecondVerifyFails() throws Exception {
        properties.getSecurity().setExposeDevCodes(true);
        String resp = postJson("/auth/otp/send", "{\"destination\":\"user@example.com\"}")
                .andReturn().getResponse().getContentAsString();
        String otp = new ObjectMapper().readTree(resp).path("data").path("devOtp").asText();
        String body = "{\"destination\":\"user@example.com\",\"otp\":\"" + otp + "\"}";

        postJson("/auth/otp/verify", body)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.verified").value(true))
                .andExpect(jsonPath("$.data.tokens.accessToken").value("access-jwt"));
        postJson("/auth/otp/verify", body).andExpect(status().isBadRequest());
        Mockito.verify(userRepository, Mockito.atLeastOnce()).findByEmailIgnoreCase("user@example.com");
    }
}
