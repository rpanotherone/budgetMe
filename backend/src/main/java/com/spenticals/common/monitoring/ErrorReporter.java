package com.spenticals.common.monitoring;

/**
 * Error-monitoring hook (17-lite). The API calls {@link #report} for every unexpected (500) error. The default
 * implementation only logs. To send errors to Sentry or any other tracker, define ONE bean of this type in the
 * deployment (e.g. a class that calls {@code Sentry.captureException(error)}); the default then backs off
 * ({@code @ConditionalOnMissingBean}). No vendor library is a dependency of this project.
 *
 * <p>Implementations must be fast, must not throw, and must not add request bodies, headers, tokens or e-mail
 * addresses to what they send; {@code route} is the HTTP method and path only (no query string).
 */
public interface ErrorReporter {

    void report(Throwable error, String route);
}
