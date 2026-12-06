package com.budgetme.config;

import com.budgetme.config.properties.BudgetMeProperties;
import com.budgetme.infrastructure.ai.AiClient;
import com.budgetme.infrastructure.ai.NoopAiClient;
import com.budgetme.infrastructure.notification.email.EmailClient;
import com.budgetme.infrastructure.notification.email.NoopEmailClient;
import com.budgetme.infrastructure.notification.email.SelfHostedEmailClient;
import com.budgetme.infrastructure.notification.push.NoopPushNotificationGateway;
import com.budgetme.infrastructure.notification.push.PushNotificationGateway;
import com.budgetme.infrastructure.notification.sms.NoopSmsGateway;
import com.budgetme.infrastructure.notification.sms.SmsGateway;
import com.budgetme.infrastructure.notification.whatsapp.NoopWhatsappGateway;
import com.budgetme.infrastructure.notification.whatsapp.WhatsappGateway;
import com.budgetme.infrastructure.payment.NoopPaymentGateway;
import com.budgetme.infrastructure.payment.PaymentGateway;
import com.budgetme.infrastructure.storage.NoopStorageClient;
import com.budgetme.infrastructure.storage.StorageClient;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class IntegrationConfig {

    @Bean
    public StorageClient storageClient(BudgetMeProperties properties) {
        String provider = properties.getStorage().getProvider();
        if (isDisabled(provider)) {
            return new NoopStorageClient();
        }
        throw unsupportedProvider("storage", provider);
    }

    @Bean
    public EmailClient emailClient(BudgetMeProperties properties) {
        String provider = properties.getNotification().getEmail().getProvider();
        if (isDisabled(provider)) {
            return new NoopEmailClient();
        }
        if ("selfhosted".equalsIgnoreCase(provider)) {
            BudgetMeProperties.Email email = properties.getNotification().getEmail();
            if (isBlank(email.getBaseUrl()) || isBlank(email.getApiKey())) {
                throw new IllegalStateException(
                        "email provider 'selfhosted' needs EMAIL_SERVICE_URL and EMAIL_SERVICE_API_KEY");
            }
            return new SelfHostedEmailClient(email.getBaseUrl(), email.getApiKey(), email.getConnectTimeoutMs(),
                    email.getReadTimeoutMs(), email.getRetries());
        }
        throw unsupportedProvider("email", provider);
    }

    @Bean
    public SmsGateway smsGateway(BudgetMeProperties properties) {
        String provider = properties.getNotification().getSms().getProvider();
        if (isDisabled(provider)) {
            return new NoopSmsGateway();
        }
        throw unsupportedProvider("sms", provider);
    }

    @Bean
    public WhatsappGateway whatsappGateway(BudgetMeProperties properties) {
        String provider = properties.getNotification().getWhatsapp().getProvider();
        if (isDisabled(provider)) {
            return new NoopWhatsappGateway();
        }
        throw unsupportedProvider("whatsapp", provider);
    }

    @Bean
    public PushNotificationGateway pushNotificationGateway(BudgetMeProperties properties) {
        String provider = properties.getNotification().getPush().getProvider();
        if (isDisabled(provider)) {
            return new NoopPushNotificationGateway();
        }
        throw unsupportedProvider("push", provider);
    }

    @Bean
    public PaymentGateway paymentGateway(BudgetMeProperties properties) {
        String provider = properties.getPayment().getProvider();
        if (isDisabled(provider)) {
            return new NoopPaymentGateway();
        }
        throw unsupportedProvider("payment", provider);
    }

    @Bean
    public AiClient aiClient(BudgetMeProperties properties) {
        String provider = properties.getAi().getProvider();
        if (isDisabled(provider)) {
            return new NoopAiClient();
        }
        throw unsupportedProvider("ai", provider);
    }

    private boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    private boolean isDisabled(String provider) {
        return provider == null || provider.isBlank() || "disabled".equalsIgnoreCase(provider);
    }

    private IllegalStateException unsupportedProvider(String integration, String provider) {
        return new IllegalStateException("Unsupported " + integration + " provider configured: " + provider);
    }
}
