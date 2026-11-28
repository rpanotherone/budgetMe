package com.budgetme.groups.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.budgetme.auth.service.InMemoryVerificationCodeStore;
import com.budgetme.common.exception.TooManyRequestsException;
import com.budgetme.config.properties.BudgetMeProperties;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class GroupJoinThrottleTest {

    private BudgetMeProperties properties(int perUser, int perIp) {
        BudgetMeProperties p = new BudgetMeProperties();
        p.getSecurity().getGroupJoinThrottle().setMaxAttemptsPerUser(perUser);
        p.getSecurity().getGroupJoinThrottle().setMaxAttemptsPerIp(perIp);
        return p;
    }

    @Test
    void defaultsAreTenPerUserAndThirtyPerIpPerFifteenMinutes() {
        var c = new BudgetMeProperties().getSecurity().getGroupJoinThrottle();
        assertThat(c.isEnabled()).isTrue();
        assertThat(c.getMaxAttemptsPerUser()).isEqualTo(10);
        assertThat(c.getMaxAttemptsPerIp()).isEqualTo(30);
        assertThat(c.getWindowMinutes()).isEqualTo(15);
    }

    @Test
    void blocksTheUserAfterTheLimitWithARetryAfter() {
        var throttle = new GroupJoinThrottle(new InMemoryVerificationCodeStore(), properties(3, 100));
        UUID user = UUID.randomUUID();
        for (int i = 0; i < 3; i++) {
            throttle.begin(user, "1.1.1.1");
        }
        assertThatThrownBy(() -> throttle.begin(user, "1.1.1.1")).isInstanceOfSatisfying(TooManyRequestsException.class,
                e -> assertThat(e.getRetryAfterSeconds()).isBetween(1L, 15L * 60));
        // another user from another IP is unaffected
        throttle.begin(UUID.randomUUID(), "2.2.2.2");
    }

    @Test
    void blocksAnIpAcrossManyUsers() {
        var throttle = new GroupJoinThrottle(new InMemoryVerificationCodeStore(), properties(100, 3));
        for (int i = 0; i < 3; i++) {
            throttle.begin(UUID.randomUUID(), "1.1.1.1");
        }
        assertThatThrownBy(() -> throttle.begin(UUID.randomUUID(), "1.1.1.1")).isInstanceOf(TooManyRequestsException.class);
        throttle.begin(UUID.randomUUID(), "9.9.9.9"); // other IP is fine
    }

    @Test
    void unknownIpIsCountedUnderOneKeyAndDisabledMeansNoLimit() {
        var throttle = new GroupJoinThrottle(new InMemoryVerificationCodeStore(), properties(100, 1));
        throttle.begin(UUID.randomUUID(), null);
        assertThatThrownBy(() -> throttle.begin(UUID.randomUUID(), " ")).isInstanceOf(TooManyRequestsException.class);

        BudgetMeProperties off = properties(1, 1);
        off.getSecurity().getGroupJoinThrottle().setEnabled(false);
        var disabled = new GroupJoinThrottle(new InMemoryVerificationCodeStore(), off);
        UUID user = UUID.randomUUID();
        for (int i = 0; i < 20; i++) {
            disabled.begin(user, "1.1.1.1");
        }
    }
}
