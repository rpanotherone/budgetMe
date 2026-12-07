package com.spenticals.auth.e2e;

/** The RateLimitE2ETest cases against a REAL Redis (SPENTICALS_TEST_REDIS_URL; see AuthApiHarness#redisReal). */
class RateLimitRedisE2ETest extends RateLimitE2ETest {

    @Override
    protected AuthApiHarness create(String... extra) throws Exception {
        String[] all = new String[RATE_ARGS.length + extra.length];
        System.arraycopy(RATE_ARGS, 0, all, 0, RATE_ARGS.length);
        System.arraycopy(extra, 0, all, RATE_ARGS.length, extra.length);
        return AuthApiHarness.redisReal(all);
    }
}
