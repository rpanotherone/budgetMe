package com.budgetme.auth.service;

import java.time.Duration;
import java.util.Optional;

public interface VerificationCodeStore {

    void put(String key, String value, Duration ttl);

    Optional<String> consume(String key);
}
