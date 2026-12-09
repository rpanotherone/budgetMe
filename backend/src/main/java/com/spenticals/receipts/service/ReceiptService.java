package com.spenticals.receipts.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ForbiddenException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.users.service.CurrentUserService;
import java.io.IOException;
import java.io.InputStream;
import java.security.Principal;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** One photo per transaction. Reading follows the group; changing follows who may change the transaction. */
@Service
public class ReceiptService {

    public static final int MAX_BYTES = 2 * 1024 * 1024;

    public record Receipt(String contentType, byte[] data) {
    }

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final JdbcTemplate jdbc;

    public ReceiptService(CurrentUserService currentUserService, GroupAccessService accessService, JdbcTemplate jdbc) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Receipt get(Principal principal, UUID groupId, UUID transactionId) {
        accessService.requireMember(groupId, principal);
        owner(groupId, transactionId);
        return jdbc.query("select content_type, data from receipt where transaction_id = ?",
                        (rs, i) -> new Receipt(rs.getString("content_type"), rs.getBytes("data")), transactionId)
                .stream().findFirst()
                .orElseThrow(() -> new ResourceNotFoundException("Receipt not found"));
    }

    /** Adds or replaces. The stream is read only as far as the limit. */
    @Transactional
    public void put(Principal principal, UUID groupId, UUID transactionId, InputStream body) {
        GroupAccess access = writable(principal, groupId, transactionId);
        store(transactionId, access.user().getId(), read(body));
    }

    /** Used by put and by the upload of an offline profile. */
    public void store(UUID transactionId, UUID userId, byte[] data) {
        if (data.length > MAX_BYTES) {
            throw new BadRequestException("The photo is larger than 2 MB");
        }
        jdbc.update("insert into receipt (transaction_id, content_type, data, created_by) values (?, ?, ?, ?) "
                + "on conflict (transaction_id) do update set content_type = excluded.content_type, "
                + "data = excluded.data, created_by = excluded.created_by, created_at = now()",
                transactionId, contentType(data), data, userId);
    }

    @Transactional
    public void delete(Principal principal, UUID groupId, UUID transactionId) {
        writable(principal, groupId, transactionId);
        if (jdbc.update("delete from receipt where transaction_id = ?", transactionId) == 0) {
            throw new ResourceNotFoundException("Receipt not found");
        }
    }

    public static byte[] read(InputStream body) {
        try {
            byte[] data = body.readNBytes(MAX_BYTES + 1);
            if (data.length > MAX_BYTES) {
                throw new BadRequestException("The photo is larger than 2 MB");
            }
            return data;
        } catch (IOException e) {
            throw new BadRequestException("The photo could not be read");
        }
    }

    /** The type is taken from the bytes, never from what the sender claims. */
    private static String contentType(byte[] d) {
        if (d.length > 3 && (d[0] & 0xff) == 0xff && (d[1] & 0xff) == 0xd8 && (d[2] & 0xff) == 0xff) {
            return "image/jpeg";
        }
        if (d.length > 8 && (d[0] & 0xff) == 0x89 && d[1] == 'P' && d[2] == 'N' && d[3] == 'G') {
            return "image/png";
        }
        throw new BadRequestException("Only JPEG and PNG photos can be attached");
    }

    private UUID owner(UUID groupId, UUID transactionId) {
        List<UUID> owners = jdbc.queryForList(
                "select user_id from transactions where id = ? and group_id = ? and deleted_at is null",
                UUID.class, transactionId, groupId);
        if (owners.isEmpty()) {
            throw new ResourceNotFoundException("Transaction not found");
        }
        return owners.get(0);
    }

    private GroupAccess writable(Principal principal, UUID groupId, UUID transactionId) {
        GroupAccess access = accessService.requireRoleForUpdate(groupId,
                currentUserService.requireActiveUser(principal), MemberRole.EDITOR);
        UUID owner = owner(groupId, transactionId);
        if (access.role() != MemberRole.ADMIN && !access.user().getId().equals(owner)) {
            throw new ForbiddenException("Only an admin or the person who added it can change its receipt");
        }
        return access;
    }
}
