package com.spenticals.auth.e2e;

/** OT-API-13: the OtpResendCooldownE2ETest cases against a REAL Redis (SPENTICALS_TEST_REDIS_URL). */
class OtpResendCooldownRedisE2ETest extends OtpResendCooldownE2ETest {

    @Override
    protected AuthApiHarness create() throws Exception {
        return AuthApiHarness.redisReal(BASE);
    }
}
