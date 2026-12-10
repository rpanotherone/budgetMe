package com.spenticals.config;

import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.infrastructure.ai.AiClient;
import com.spenticals.infrastructure.ai.NoopAiClient;
import com.spenticals.infrastructure.notification.email.EmailClient;
import com.spenticals.infrastructure.notification.email.NoopEmailClient;
import com.spenticals.infrastructure.notification.email.SelfHostedEmailClient;
import com.spenticals.infrastructure.notification.push.FcmPushNotificationGateway;
import com.spenticals.infrastructure.notification.push.NoopPushNotificationGateway;
import com.spenticals.infrastructure.notification.push.PushNotificationGateway;
import com.spenticals.infrastructure.notification.sms.NoopSmsGateway;
import com.spenticals.infrastructure.notification.sms.SelfHostedSmsGateway;
import com.spenticals.infrastructure.notification.sms.SmsGateway;
import com.spenticals.infrastructure.notification.whatsapp.NoopWhatsappGateway;
import com.spenticals.infrastructure.notification.whatsapp.WhatsappGateway;
import com.spenticals.infrastructure.payment.NoopPaymentGateway;
import com.spenticals.infrastructure.payment.PaymentGateway;
import com.spenticals.infrastructure.storage.NoopStorageClient;
import com.spenticals.infrastructure.storage.StorageClient;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class IntegrationConfig {

    @Bean
    public StorageClient storageClient(SpenticalsProperties properties) {
        String provider = properties.getStorage().getProvider();
        if (isDisabled(provider)) {
            return new NoopStorageClient();
        }
        throw unsupportedProvider("storage", provider);
    }

    @Bean
    public EmailClient emailClient(SpenticalsProperties properties) {
        String provider = properties.getNotification().getEmail().getProvider();
        if (isDisabled(provider)) {
            return new NoopEmailClient();
        }
        if ("selfhosted".equalsIgnoreCase(provider)) {
            SpenticalsProperties.Email email = properties.getNotification().getEmail();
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
    public SmsGateway smsGateway(SpenticalsProperties properties) {
        String provider = properties.getNotification().getSms().getProvider();
        if (isDisabled(provider)) {
            return new NoopSmsGateway();
        }
        if ("selfhosted".equalsIgnoreCase(provider)) {
            SpenticalsProperties.Sms sms = properties.getNotification().getSms();
            if (isBlank(sms.getBaseUrl()) || isBlank(sms.getApiKey())) {
                throw new IllegalStateException(
                        "sms provider 'selfhosted' needs SMS_SERVICE_URL and SMS_SERVICE_API_KEY");
            }
            return new SelfHostedSmsGateway(sms.getBaseUrl(), sms.getApiKey(), sms.getConnectTimeoutMs(),
                    sms.getReadTimeoutMs());
        }
        throw unsupportedProvider("sms", provider);
    }

    @Bean
    public WhatsappGateway whatsappGateway(SpenticalsProperties properties) {
        String provider = properties.getNotification().getWhatsapp().getProvider();
        if (isDisabled(provider)) {
            return new NoopWhatsappGateway();
        }
        throw unsupportedProvider("whatsapp", provider);
    }

    @Bean
    public PushNotificationGateway pushNotificationGateway(SpenticalsProperties properties) {
        String provider = properties.getNotification().getPush().getProvider();
        if (isDisabled(provider)) {
            return new NoopPushNotificationGateway();
        }
        if ("fcm".equalsIgnoreCase(provider)) {
            String path = properties.getNotification().getPush().getFirebaseCredentialsPath();
            if (isBlank(path)) {
                throw new IllegalStateException("PUSH_PROVIDER=fcm needs FIREBASE_CREDENTIALS_PATH");
            }
            return new FcmPushNotificationGateway(java.nio.file.Path.of(path));
        }
        throw unsupportedProvider("push", provider);
    }

    @Bean
    public PaymentGateway paymentGateway(SpenticalsProperties properties) {
        String provider = properties.getPayment().getProvider();
        if (isDisabled(provider)) {
            return new NoopPaymentGateway();
        }
        throw unsupportedProvider("payment", provider);
    }

    @Bean
    public AiClient aiClient(SpenticalsProperties properties) {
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
