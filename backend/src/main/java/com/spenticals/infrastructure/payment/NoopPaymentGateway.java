package com.spenticals.infrastructure.payment;

import java.math.BigDecimal;

public class NoopPaymentGateway implements PaymentGateway {

    @Override
    public String createOrder(BigDecimal amount, String currency, String reference) {
        throw new UnsupportedOperationException("Payment provider is disabled");
    }
}
