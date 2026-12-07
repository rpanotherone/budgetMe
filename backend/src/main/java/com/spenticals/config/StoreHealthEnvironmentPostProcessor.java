package com.spenticals.config;

import java.util.Map;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;

/**
 * With {@code spenticals.stores.type=memory} nothing uses Redis, so its health indicator must not probe localhost:6379
 * and report DOWN. Registered with the lowest precedence, so an explicit {@code management.health.redis.enabled}
 * setting still wins.
 */
public class StoreHealthEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    static final String SOURCE = "spenticalsMemoryStoreHealth";

    @Override
    public int getOrder() {
        return Ordered.LOWEST_PRECEDENCE - 1;
    }

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        if ("memory".equals(environment.getProperty("spenticals.stores.type"))) {
            environment.getPropertySources().addLast(
                    new MapPropertySource(SOURCE, Map.of("management.health.redis.enabled", "false")));
        }
    }
}
