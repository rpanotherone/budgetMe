package com.spenticals.groups.service;

import com.spenticals.groups.dto.CreateGroupRequest;
import com.spenticals.groups.dto.GroupResponse;
import com.spenticals.groups.dto.GroupSummaryResponse;
import com.spenticals.groups.dto.UpdateGroupRequest;
import java.security.Principal;
import java.util.List;
import java.util.UUID;

public interface GroupService {

    /** Creates a FAMILY or BUSINESS group; the caller becomes its owner and ADMIN. */
    GroupResponse create(Principal principal, CreateGroupRequest request);

    /** The caller's active groups with their role and member count. */
    List<GroupSummaryResponse> listMine(Principal principal);

    GroupResponse get(Principal principal, UUID groupId);

    /** ADMIN only: rename and/or replace the settings. */
    GroupResponse update(Principal principal, UUID groupId, UpdateGroupRequest request);

    /** ADMIN only: soft delete (archive). A PERSONAL group cannot be deleted. */
    void delete(Principal principal, UUID groupId);
}
