package com.budgetme.auth.service;

import java.lang.reflect.Proxy;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.data.redis.core.script.RedisScript;

/**
 * Faithful in-test fake of the Redis commands the stores use: SET key value PX, GET, GETDEL, DEL, and the increment Lua
 * script (INCR + PEXPIRE on creation, emulated after checking the script text). Records keys, TTLs and script calls.
 * Single-command operations are atomic via synchronized, like Redis.
 */
class FakeStringRedisTemplate extends StringRedisTemplate {

    record Cell(String value, long expiresAtMs) {
    }

    final Map<String, Cell> data = new ConcurrentHashMap<>();
    final List<String> scriptsRun = new ArrayList<>();
    final List<List<String>> scriptKeys = new ArrayList<>();
    final List<List<Object>> scriptArgs = new ArrayList<>();
    final Map<String, Duration> lastTtl = new ConcurrentHashMap<>();
    private final ValueOperations<String, String> ops = buildOps();

    private Cell live(String k) {
        Cell c = data.get(k);
        if (c != null && c.expiresAtMs() <= System.currentTimeMillis()) {
            data.remove(k);
            return null;
        }
        return c;
    }

    @SuppressWarnings("unchecked")
    private ValueOperations<String, String> buildOps() {
        return (ValueOperations<String, String>) Proxy.newProxyInstance(getClass().getClassLoader(),
                new Class<?>[] {ValueOperations.class}, (p, m, a) -> {
                    synchronized (this) {
                        switch (m.getName()) {
                            case "set": {
                                if (a.length != 3 || !(a[2] instanceof Duration)) {
                                    throw new UnsupportedOperationException("set variant");
                                }
                                Duration ttl = (Duration) a[2];
                                if (ttl.isZero() || ttl.isNegative()) {
                                    throw new IllegalArgumentException("invalid expire time (Redis rejects)");
                                }
                                lastTtl.put((String) a[0], ttl);
                                data.put((String) a[0],
                                        new Cell((String) a[1], System.currentTimeMillis() + ttl.toMillis()));
                                return null;
                            }
                            case "get": {
                                Cell c = live((String) a[0]);
                                return c == null ? null : c.value();
                            }
                            case "getAndDelete": {
                                Cell c = live((String) a[0]);
                                data.remove((String) a[0]);
                                return c == null ? null : c.value();
                            }
                            case "toString":
                                return "FakeValueOps";
                            case "hashCode":
                                return 1;
                            case "equals":
                                return p == a[0];
                            default:
                                throw new UnsupportedOperationException(m.getName());
                        }
                    }
                });
    }

    @Override
    public ValueOperations<String, String> opsForValue() {
        return ops;
    }

    @Override
    public synchronized Boolean delete(String key) {
        return data.remove(key) != null;
    }

    @Override
    @SuppressWarnings("unchecked")
    public synchronized <T> T execute(RedisScript<T> script, List<String> keys, Object... args) {
        String s = script.getScriptAsString();
        scriptsRun.add(s);
        scriptKeys.add(new ArrayList<>(keys));
        scriptArgs.add(List.of(args));
        if (s.contains("redis.call('GET', KEYS[1]) == ARGV[1]") && s.contains("redis.call('DEL', KEYS[1])")) {
            Cell cur = live(keys.get(0));
            if (cur != null && cur.value().equals(args[0])) {
                data.remove(keys.get(0));
                return (T) Long.valueOf(1);
            }
            return (T) Long.valueOf(0);
        }
        if (!s.contains("INCR") || !s.contains("PEXPIRE")) {
            throw new UnsupportedOperationException("unknown script");
        }
        String k = keys.get(0);
        Cell c = live(k);
        long n = c == null ? 1 : Long.parseLong(c.value()) + 1;
        long exp = c == null ? System.currentTimeMillis() + Long.parseLong((String) args[0]) : c.expiresAtMs();
        data.put(k, new Cell(String.valueOf(n), exp));
        return (T) Long.valueOf(n);
    }
}
