package com.spenticals.transactions.service;

import com.spenticals.transactions.dto.CreateTransactionRequest;
import com.spenticals.transactions.dto.TransactionListQuery;
import com.spenticals.transactions.dto.TransactionPageResponse;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.dto.TransactionSummaryResponse;
import com.spenticals.transactions.dto.UpdateTransactionRequest;
import java.security.Principal;
import java.time.LocalDate;
import java.util.UUID;

/**
 * Income and expense transactions of a group. Reads need membership; writes need ADMIN or EDITOR (an EDITOR only
 * changes their own rows) and lock the group row.
 */
public interface TransactionService {

    TransactionResponse create(Principal principal, UUID groupId, CreateTransactionRequest request);

    TransactionPageResponse list(Principal principal, UUID groupId, TransactionListQuery query);

    TransactionResponse get(Principal principal, UUID groupId, UUID transactionId);

    TransactionResponse update(Principal principal, UUID groupId, UUID transactionId, UpdateTransactionRequest request);

    void delete(Principal principal, UUID groupId, UUID transactionId);

    TransactionSummaryResponse summary(Principal principal, UUID groupId, LocalDate from, LocalDate to);
}
