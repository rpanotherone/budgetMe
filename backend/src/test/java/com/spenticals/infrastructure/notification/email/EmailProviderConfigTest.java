package com.spenticals.infrastructure.notification.email;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.config.IntegrationConfig;
import com.spenticals.config.properties.SpenticalsProperties;
import org.junit.jupiter.api.Test;

class EmailProviderConfigTest {

    private static SpenticalsProperties props(String provider, String url, String key) {
        SpenticalsProperties p = new SpenticalsProperties();
        p.getNotification().getEmail().setProvider(provider);
        p.getNotification().getEmail().setBaseUrl(url);
        p.getNotification().getEmail().setApiKey(key);
        return p;
    }

    private final IntegrationConfig config = new IntegrationConfig();

    @Test
    void defaultAndBlankAreDisabled() {
        for (String p : new String[] {null, "", "disabled", "DISABLED"}) {
            EmailClient c = config.emailClient(props(p, null, null));
            assertThat(c).isInstanceOf(NoopEmailClient.class);
            assertThat(c.enabled()).isFalse();
        }
    }

    @Test
    void selfhostedBuildsTheClient() {
        EmailClient c = config.emailClient(props("SelfHosted", "http://localhost:8090", "k"));
        assertThat(c).isInstanceOf(SelfHostedEmailClient.class);
        assertThat(c.enabled()).isTrue();
    }

    @Test
    void selfhostedWithoutUrlOrKeyFailsFast() {
        assertThatThrownBy(() -> config.emailClient(props("selfhosted", "", "k"))).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> config.emailClient(props("selfhosted", "http://x", null))).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void unknownProviderStillFails() {
        assertThatThrownBy(() -> config.emailClient(props("sendgrid", null, null))).isInstanceOf(IllegalStateException.class);
    }
}
