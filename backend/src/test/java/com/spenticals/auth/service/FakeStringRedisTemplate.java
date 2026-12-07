package com.spenticals.auth.service;

import java.lang.reflect.Proxy;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Collection;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.data.redis.core.SetOperations;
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
    final Map<String, Set<String>> sets = new ConcurrentHashMap<>();
    final Map<String, Duration> setTtl = new ConcurrentHashMap<>();
    private final ValueOperations<String, String> ops = buildOps();
    private final SetOperations<String, String> setOps = buildSetOps();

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

    @SuppressWarnings("unchecked")
    private SetOperations<String, String> buildSetOps() {
        return (SetOperations<String, String>) Proxy.newProxyInstance(getClass().getClassLoader(),
                new Class<?>[] {SetOperations.class}, (p, m, a) -> {
                    synchronized (this) {
                        switch (m.getName()) {
                            case "add": {
                                Set<String> s = sets.computeIfAbsent((String) a[0], k -> ConcurrentHashMap.newKeySet());
                                long added = 0;
                                for (Object v : (Object[]) a[1]) {
                                    added += s.add((String) v) ? 1 : 0;
                                }
                                return added;
                            }
                            case "remove": {
                                Set<String> s = sets.get((String) a[0]);
                                long removed = 0;
                                if (s != null) {
                                    for (Object v : (Object[]) a[1]) {
                                        removed += s.remove(v) ? 1 : 0;
                                    }
                                }
                                return removed;
                            }
                            case "members": {
                                Set<String> s = sets.get((String) a[0]);
                                return s == null ? Set.of() : Set.copyOf(s);
                            }
                            case "toString":
                                return "FakeSetOps";
                            case "hashCode":
                                return 2;
                            case "equals":
                                return p == a[0];
                            default:
                                throw new UnsupportedOperationException(m.getName());
                        }
                    }
                });
    }

    @Override
    public SetOperations<String, String> opsForSet() {
        return setOps;
    }

    @Override
    public synchronized Long getExpire(String key, java.util.concurrent.TimeUnit unit) {
        Cell c = live(key);
        if (c == null) {
            return -2L;
        }
        return unit.convert(Math.max(1, c.expiresAtMs() - System.currentTimeMillis()), java.util.concurrent.TimeUnit.MILLISECONDS);
    }

    @Override
    public synchronized Boolean expire(String key, Duration timeout) {
        if (!sets.containsKey(key) && !data.containsKey(key)) {
            return false;
        }
        setTtl.put(key, timeout);
        return true;
    }

    @Override
    public synchronized Long delete(Collection<String> keys) {
        long n = 0;
        for (String k : keys) {
            n += delete(k) ? 1 : 0;
        }
        return n;
    }

    @Override
    public synchronized Boolean delete(String key) {
        boolean hadSet = sets.remove(key) != null;
        return data.remove(key) != null || hadSet;
    }

    @Override
    @SuppressWarnings("unchecked")
    public synchronized <T> T execute(RedisScript<T> script, List<String> keys, Object... args) {
        String s = script.getScriptAsString();
        scriptsRun.add(s);
        scriptKeys.add(new ArrayList<>(keys));
        scriptArgs.add(List.of(args));
        if (s.contains("'SADD'") && s.contains("'SET'")) { // refresh create: SET + SADD + PEXPIRE(max)
            if (live(keys.get(1)) != null) { // index key holds a string: foreign type, refuse before any write
                return (T) Long.valueOf(-1);
            }
            long ttlMs = Long.parseLong((String) args[1]);
            data.put(keys.get(0), new Cell((String) args[0], System.currentTimeMillis() + ttlMs));
            lastTtl.put(keys.get(0), Duration.ofMillis(ttlMs));
            sets.computeIfAbsent(keys.get(1), k -> ConcurrentHashMap.newKeySet()).add((String) args[2]);
            Duration cur = setTtl.get(keys.get(1));
            if (cur == null || cur.toMillis() < ttlMs) {
                setTtl.put(keys.get(1), Duration.ofMillis(ttlMs));
            }
            return (T) Long.valueOf(1);
        }
        if (s.contains("'SMEMBERS'")) { // refresh revoke-all
            if (live(keys.get(0)) != null) {
                return (T) Long.valueOf(-1);
            }
            Set<String> members = sets.remove(keys.get(0));
            setTtl.remove(keys.get(0));
            long n = 0;
            if (members != null) {
                for (String h : members) {
                    data.remove(args[0] + h);
                    n++;
                }
            }
            return (T) Long.valueOf(n);
        }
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
