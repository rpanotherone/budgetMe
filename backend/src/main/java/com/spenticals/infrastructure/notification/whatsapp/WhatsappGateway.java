package com.spenticals.infrastructure.notification.whatsapp;

public interface WhatsappGateway {

    void send(String phoneNumber, String message);
}
