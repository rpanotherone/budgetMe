package com.spenticals.transactions.service;

import com.spenticals.transactions.dto.CreateTransactionRequest;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Create with an {@code Idempotency-Key}: an entry added offline is sent until the app gets an answer, and must exist
 * once. The key is claimed in the same transaction as the insert, so a failed create leaves no trace and a second,
 * concurrent request waits and then reads the first one's row.
 */
@Service
public class IdempotentTransactionService {

    private final TransactionService transactions;
    private final CurrentUserService users;
    private final JdbcTemplate jdbc;

    public IdempotentTransactionService(TransactionService transactions, CurrentUserService users, JdbcTemplate jdbc) {
        this.transactions = transactions;
        this.users = users;
        this.jdbc = jdbc;
    }

    @Transactional
    public TransactionResponse create(Principal principal, UUID groupId, UUID key, CreateTransactionRequest request) {
        UUID user = users.requireActiveUser(principal).getId();
        int claimed = jdbc.update("insert into client_request (user_id, client_key) values (?, ?) "
                + "on conflict do nothing", user, key);
        if (claimed == 0) {
            UUID existing = jdbc.queryForObject(
                    "select transaction_id from client_request where user_id = ? and client_key = ?", UUID.class,
                    user, key);
            return transactions.get(principal, groupId, existing);
        }
        TransactionResponse created = transactions.create(principal, groupId, request);
        jdbc.update("update client_request set transaction_id = ? where user_id = ? and client_key = ?",
                created.id(), user, key);
        return created;
    }
}
