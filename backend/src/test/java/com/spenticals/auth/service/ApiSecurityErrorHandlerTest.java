package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.auth.security.ApiSecurityErrorHandler;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.BadCredentialsException;

class ApiSecurityErrorHandlerTest {

    private final ApiSecurityErrorHandler handler = new ApiSecurityErrorHandler(new ObjectMapper());

    @Test
    void unauthenticatedIs401WithApiResponseBody() throws Exception {
        MockHttpServletResponse res = new MockHttpServletResponse();
        handler.commence(new MockHttpServletRequest(), res, new BadCredentialsException("secret detail"));
        assertThat(res.getStatus()).isEqualTo(401);
        assertThat(res.getContentType()).startsWith("application/json");
        assertThat(res.getContentAsString())
                .isEqualTo("{\"success\":false,\"message\":\"Authentication required\",\"data\":null}");
        assertThat(res.getHeader("WWW-Authenticate")).isEqualTo("Bearer");
    }

    @Test
    void authenticatedButForbiddenIs403WithApiResponseBodyAndNoDetails() throws Exception {
        MockHttpServletResponse res = new MockHttpServletResponse();
        handler.handle(new MockHttpServletRequest(), res, new AccessDeniedException("role X missing"));
        assertThat(res.getStatus()).isEqualTo(403);
        assertThat(res.getContentAsString())
                .isEqualTo("{\"success\":false,\"message\":\"Access denied\",\"data\":null}");
    }
}
