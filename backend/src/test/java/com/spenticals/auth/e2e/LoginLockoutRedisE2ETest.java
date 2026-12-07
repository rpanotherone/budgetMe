package com.spenticals.auth.e2e;

/** The LoginLockoutE2ETest cases against a REAL Redis (SPENTICALS_TEST_REDIS_URL; see AuthApiHarness#redisReal). */
class LoginLockoutRedisE2ETest extends LoginLockoutE2ETest {

    @Override
    protected AuthApiHarness create() throws Exception {
        return AuthApiHarness.redisReal(BASE);
    }
}
