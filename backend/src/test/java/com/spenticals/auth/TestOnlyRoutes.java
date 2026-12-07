package com.spenticals.auth;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Routes that only exist when a test boots the app with {@code --spenticals.test.routes=true}. */
@RestController
@ConditionalOnProperty(name = "spenticals.test.routes", havingValue = "true")
class TestOnlyRoutes {

    @GetMapping("/test-only/forbidden")
    String forbidden() {
        throw new AccessDeniedException("role X missing");
    }

    @GetMapping("/test-only/boom")
    String boom() {
        throw new IllegalStateException("kaboom internal detail");
    }

    /** Public (POST /auth/**) route whose handler uses the servlet sendError API, i.e. an ERROR dispatch. */
    @org.springframework.web.bind.annotation.PostMapping("/auth/test-send-error")
    void sendError(jakarta.servlet.http.HttpServletResponse response) throws java.io.IOException {
        response.sendError(409);
    }
}
