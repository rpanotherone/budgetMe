package com.budgetme.infrastructure.notification.sms;

public interface SmsGateway {

    void send(String phoneNumber, String message);
}
