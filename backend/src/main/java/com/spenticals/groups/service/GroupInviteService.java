package com.spenticals.groups.service;

import com.spenticals.groups.dto.InviteCodeResponse;
import com.spenticals.groups.dto.JoinGroupRequest;
import com.spenticals.groups.dto.JoinResult;
import java.security.Principal;
import java.util.UUID;

/**
 * Invite channel "shareable code". Other channels (e-mail, phone) can be added later as further methods or services
 * that validate their own token and then call {@link GroupMemberService#addMember}; nothing here needs to change.
 */
public interface GroupInviteService {

    /**
     * Joins the group that owns {@code inviteCode} as VIEWER. Rate limited per user and per IP. Idempotent: a caller
     * who is already a member gets the group back (200) and keeps their role. Unknown, rotated, malformed, PERSONAL
     * and archived codes are all the same 404.
     */
    JoinResult joinByCode(Principal principal, JoinGroupRequest request, String clientIp);

    /** ADMIN only: replaces the code; the old one stops working at once. A PERSONAL group has no code (409). */
    InviteCodeResponse rotate(Principal principal, UUID groupId);
}
