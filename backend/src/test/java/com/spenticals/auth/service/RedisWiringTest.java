package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Redis key layout, TTLs per logical kind and Lua wiring, asserted against the recording fake. */
class RedisWiringTest {

    private final FakeStringRedisTemplate redis = new FakeStringRedisTemplate();
    private final RedisVerificationCodeStore codes = new RedisVerificationCodeStore(redis);

    @Test
    void sha256KnownVector() {
        assertThat(RedisKeys.sha256Hex("abc"))
                .isEqualTo("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    }

    @Test
    void keyFormatPerKind() {
        for (String kind : new String[] {"otp", "reset", "otp-verified", "otp-attempts"}) {
            String k = RedisVerificationCodeStore.redisKey(kind + ":a@b.com");
            assertThat(k).isEqualTo("spenticals:vc:" + kind + ":" + RedisKeys.sha256Hex("a@b.com"));
            assertThat(k).doesNotContain("a@b.com").doesNotContain("@");
        }
    }

    @Test
    void sameRestDifferentKindGivesDifferentKeys() {
        assertThat(RedisVerificationCodeStore.redisKey("otp:x"))
                .isNotEqualTo(RedisVerificationCodeStore.redisKey("reset:x"));
    }

    @Test
    void onlyFirstColonSplits() {
        assertThat(RedisVerificationCodeStore.redisKey("otp:a:b"))
                .isEqualTo("spenticals:vc:otp:" + RedisKeys.sha256Hex("a:b"));
    }

    @Test
    void keyWithoutColonUsesFallbackType() {
        assertThat(RedisVerificationCodeStore.redisKey("plain"))
                .isEqualTo("spenticals:vc:k:" + RedisKeys.sha256Hex("plain"));
    }

    @Test
    void ttlsPassedThrough() {
        codes.put("otp:a", "1", Duration.ofMinutes(10));
        codes.put("reset:t", "e", Duration.ofHours(1));
        codes.put("otp-verified:v", "d", Duration.ofMinutes(15));
        assertThat(redis.lastTtl.get(RedisVerificationCodeStore.redisKey("otp:a"))).isEqualTo(Duration.ofMinutes(10));
        assertThat(redis.lastTtl.get(RedisVerificationCodeStore.redisKey("reset:t"))).isEqualTo(Duration.ofHours(1));
        assertThat(redis.lastTtl.get(RedisVerificationCodeStore.redisKey("otp-verified:v")))
                .isEqualTo(Duration.ofMinutes(15));
    }

    @Test
    void noRawSecretsInStoredKeys() {
        codes.put("reset:RAW-RESET-TOKEN", "victim@example.com", Duration.ofHours(1));
        codes.put("otp:victim@example.com", "123456", Duration.ofMinutes(10));
        codes.increment("otp-attempts:victim@example.com", Duration.ofMinutes(10));
        String refresh = new RedisRefreshTokenStore(redis).create(UUID.randomUUID(),
                Instant.now().plusSeconds(100));
        assertThat(redis.data.keySet()).hasSize(4).allSatisfy(k -> {
            assertThat(k).startsWith("spenticals:");
            assertThat(k).doesNotContain("RAW-RESET-TOKEN").doesNotContain("victim").doesNotContain(refresh);
        });
    }

    @Test
    void incrementScriptWiring() {
        codes.increment("otp-attempts:a", Duration.ofMinutes(10));
        codes.increment("otp-attempts:a", Duration.ofMinutes(10));
        String s = RedisVerificationCodeStore.INCREMENT_SCRIPT.getScriptAsString();
        assertThat(s).contains("redis.call('INCR', KEYS[1])").contains("redis.call('PEXPIRE', KEYS[1], ARGV[1])")
                .contains("if c == 1 then").contains("return c");
        assertThat(s.split("PEXPIRE", -1)).hasSize(2); // exactly one PEXPIRE, guarded by creation check
        assertThat(s.indexOf("if c == 1")).isLessThan(s.indexOf("PEXPIRE"));
        assertThat(RedisVerificationCodeStore.INCREMENT_SCRIPT.getResultType()).isEqualTo(Long.class);
        String k = RedisVerificationCodeStore.redisKey("otp-attempts:a");
        assertThat(redis.scriptKeys).containsExactly(List.of(k), List.of(k));
        assertThat(redis.scriptArgs).containsExactly(List.of("600000"), List.of("600000"));
    }

    @Test
    void refreshKeyValueAndTtl() {
        UUID id = UUID.randomUUID();
        Instant exp = Instant.now().plus(Duration.ofDays(7));
        String t = new RedisRefreshTokenStore(redis).create(id, exp);
        String k = "spenticals:refresh:" + RedisKeys.sha256Hex(t);
        assertThat(redis.data.get(k).value()).isEqualTo(exp.getEpochSecond() + "|" + id);
        assertThat(redis.lastTtl.get(k).toDays()).isBetween(6L, 7L);
    }

    @Test
    void corruptRefreshValueIsRejectedNotThrown() {
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        redis.data.put(RedisRefreshTokenStore.redisKey("t"),
                new FakeStringRedisTemplate.Cell("garbage", Long.MAX_VALUE));
        assertThat(store.consume("t")).isEmpty();
    }

    @Test
    void refreshCreateAndRevokeAllAreSingleAtomicScripts() {
        UUID id = UUID.randomUUID();
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        String t = store.create(id, Instant.now().plusSeconds(600));
        String create = RedisRefreshTokenStore.CREATE_SCRIPT.getScriptAsString();
        assertThat(create).contains("'SET'").contains("'SADD'").contains("'PEXPIRE'").contains("PTTL");
        assertThat(redis.scriptKeys).hasSize(1);
        assertThat(redis.scriptKeys.get(0)).containsExactly(RedisRefreshTokenStore.redisKey(t),
                RedisRefreshTokenStore.userIndexKey(id));
        // nothing else touched Redis for the create (no separate SET/SADD/EXPIRE round trips)
        assertThat(redis.data).containsOnlyKeys(RedisRefreshTokenStore.redisKey(t));
        assertThat(redis.sets.get(RedisRefreshTokenStore.userIndexKey(id))).containsExactly(RedisKeys.sha256Hex(t));
        store.revokeAllForUser(id);
        assertThat(RedisRefreshTokenStore.REVOKE_ALL_SCRIPT.getScriptAsString()).contains("SMEMBERS").contains("DEL");
        assertThat(redis.scriptKeys).hasSize(2);
        assertThat(redis.data).isEmpty();
        assertThat(redis.sets).isEmpty();
    }

    @Test
    void indexTtlIsTheMaximumOfTheSessionTtls() {
        UUID id = UUID.randomUUID();
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        store.create(id, Instant.now().plus(Duration.ofDays(10)));
        store.create(id, Instant.now().plus(Duration.ofDays(1))); // shorter: must not shrink the index TTL
        assertThat(redis.setTtl.get(RedisRefreshTokenStore.userIndexKey(id)).toDays()).isBetween(9L, 10L);
    }

    @Test
    void wrongTypeIndexFailsCleanlyWithoutPartialState() {
        UUID id = UUID.randomUUID();
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        String index = RedisRefreshTokenStore.userIndexKey(id);
        redis.data.put(index, new FakeStringRedisTemplate.Cell("corrupt", Long.MAX_VALUE));
        org.assertj.core.api.Assertions.assertThatThrownBy(() -> store.create(id, Instant.now().plusSeconds(60)))
                .isInstanceOf(com.spenticals.common.exception.SessionStoreUnavailableException.class);
        assertThat(redis.data).containsOnlyKeys(index); // no orphan token key
        org.assertj.core.api.Assertions.assertThatThrownBy(() -> store.revokeAllForUser(id))
                .isInstanceOf(com.spenticals.common.exception.SessionStoreUnavailableException.class);
        assertThat(redis.data).containsOnlyKeys(index);
        assertThat(RedisRefreshTokenStore.CREATE_SCRIPT.getScriptAsString()).contains("TYPE").contains("return -1");
        assertThat(RedisRefreshTokenStore.REVOKE_ALL_SCRIPT.getScriptAsString()).contains("TYPE").contains("return -1");
    }
}
