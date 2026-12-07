package com.spenticals.infrastructure.notification.whatsapp;

public class NoopWhatsappGateway implements WhatsappGateway {

    @Override
    public void send(String phoneNumber, String message) {
        throw new UnsupportedOperationException("WhatsApp provider is disabled");
    }
}
