package com.budgetme.infrastructure.payment;

import java.math.BigDecimal;

public interface PaymentGateway {

    String createOrder(BigDecimal amount, String currency, String reference);
}
