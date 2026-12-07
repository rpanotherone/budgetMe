package com.spenticals.common.monitoring;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class MonitoringConfig {

    private static final Logger log = LoggerFactory.getLogger("spenticals.error-report");

    /** Default: one structured log line (class and route, no message, no stack) so a log shipper can alert on it. */
    @Bean
    @ConditionalOnMissingBean(ErrorReporter.class)
    public ErrorReporter loggingErrorReporter() {
        return (error, route) -> log.error("unexpected_error type={} route={}", error.getClass().getName(), route);
    }
}
