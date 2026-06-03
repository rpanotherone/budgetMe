package com.budgetme.infrastructure.notification.whatsapp;

public interface WhatsappGateway {

    void send(String phoneNumber, String message);
}
